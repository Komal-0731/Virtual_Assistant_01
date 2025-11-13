import 'dart:async';
import 'dart:ui';
import 'dart:js' as js;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isListening = false;
  String _recognizedText = "Tap the mic and start speaking...";
  User? user;
  late AnimationController _animController;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    user = _auth.currentUser;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulse = Tween<double>(begin: 1.0, end: 1.35).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _flutterTts.stop();
    _animController.dispose();
    super.dispose();
  }

  // ✅ Text-to-Speech
  Future<void> _speak(String text) async {
    await _flutterTts.setLanguage("en-IN");
    await _flutterTts.setPitch(1.0);
    await _flutterTts.speak(text);
    await saveCommandToFirestore(_recognizedText, text);
  }

  // ✅ Web Speech Recognition (uses JS)
  void _startWebListening() {
    setState(() {
      _recognizedText = "Listening...";
    });

    js.context.callMethod('startListening', [
      js.allowInterop((result) async {
        setState(() => _recognizedText = result);
        if (result.isNotEmpty && !result.startsWith("Error")) {
          await _processCommand(result.toLowerCase());
        } else {
          await _speak("Sorry, I couldn't hear you properly.");
        }
      })
    ]);
  }

  // ✅ Mic activation (for both platforms)
  Future<void> _listen() async {
    if (kIsWeb) {
      // Use browser speech recognition for web
      _startWebListening();
    } else {
      // Android/iOS: use speech_to_text plugin
      if (!_isListening) {
        bool available = await _speech.initialize();
        if (available) {
          setState(() => _isListening = true);
          _animController.repeat(reverse: true);
          _speech.listen(
            onResult: (result) {
              final words = result.recognizedWords;
              setState(() => _recognizedText = words);
              if (result.finalResult) {
                _processCommand(words.toLowerCase());
              }
            },
            listenFor: const Duration(seconds: 8),
          );
        } else {
          await _speak("Speech recognition not available on this device.");
        }
      } else {
        setState(() => _isListening = false);
        _animController.stop();
        _animController.reset();
        _speech.stop();
      }
    }
  }

  // ✅ Save voice logs to Firestore
  Future<void> saveCommandToFirestore(String command, String response) async {
    try {
      final uid = user?.uid;
      if (uid == null) return;
      await _firestore.collection('users').doc(uid).collection('commands').add({
        'command': command,
        'response': response,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  // ✅ Command processing logic
  Future<void> _processCommand(String command) async {
    await saveCommandToFirestore(command, '');

    if (command.contains('hello') || command.contains('hi')) {
      final resp =
          'Hello ${user?.email?.split('@')[0] ?? 'User'}, how can I help you today?';
      await _speak(resp);
    } else if (command.contains('time')) {
      final now = DateTime.now();
      final resp =
          'The time is ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
      await _speak(resp);
    } else if (command.contains('open google')) {
      await _speak('Opening Google');
      await launchUrl(Uri.parse('https://www.google.com'));
    } else if (command.startsWith('search')) {
      final query = command.replaceFirst('search', '').trim();
      if (query.isEmpty) {
        await _speak('What do you want me to search?');
      } else {
        await _speak('Searching for $query');
        await launchUrl(Uri.parse(
            'https://www.google.com/search?q=${Uri.encodeComponent(query)}'));
      }
    } else if (command.contains('play music')) {
      await _speak('Playing music on YouTube Music');
      await launchUrl(Uri.parse('https://music.youtube.com/'));
    } else if (command.contains('news')) {
      await _speak('Opening Google News');
      await launchUrl(Uri.parse('https://news.google.com/'));
    } else if (command.contains('logout')) {
      await _speak('Logging out');
      await _auth.signOut();
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    } else {
      await _speak(
          "Sorry, I didn't understand that. Try 'search', 'play music', or 'time'.");
    }
  }

  // ✅ User Interface
  @override
  Widget build(BuildContext context) {
    final userName = user?.email?.split('@')[0] ?? 'User';

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
            child: AppBar(
              backgroundColor: Colors.white.withOpacity(0.12),
              elevation: 0,
              title: const Text(
                'Virtual Voice Assistant',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              actions: [
                IconButton(
                  icon: const Icon(Icons.history, color: Colors.white),
                  onPressed: () {
                    Navigator.pushNamed(context, '/assistant');
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.logout, color: Colors.white),
                  onPressed: () async {
                    await _auth.signOut();
                    if (mounted) {
                      Navigator.pushReplacementNamed(context, '/login');
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/virtual_voice.jpg', fit: BoxFit.cover),
          Container(color: Colors.black.withOpacity(0.6)),
          Padding(
            padding: const EdgeInsets.only(top: 120, left: 16, right: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  'Hello, $userName 👋',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    _recognizedText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // ✅ Mic Button
                ScaleTransition(
                  scale: _pulse,
                  child: GestureDetector(
                    onTap: _listen,
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: _isListening
                              ? [Colors.redAccent, Colors.red]
                              : [Colors.deepPurple, Colors.purpleAccent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _isListening
                                ? Colors.redAccent.withOpacity(0.5)
                                : Colors.purpleAccent.withOpacity(0.5),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.mic,
                          color: Colors.white, size: 40),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                // ✅ Quick buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _quickButton('Search', Icons.search, () async {
                      await launchUrl(Uri.parse(
                          'https://www.google.com/search?q=Flutter'));
                    }),
                    _quickButton('Music', Icons.music_note, () async {
                      await launchUrl(Uri.parse('https://music.youtube.com/'));
                    }),
                    _quickButton('News', Icons.newspaper, () async {
                      await launchUrl(Uri.parse('https://news.google.com/'));
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickButton(String label, IconData icon, VoidCallback onTap) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ],
    );
  }
}
