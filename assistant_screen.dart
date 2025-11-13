import 'package:flutter/material.dart';
import '../services/voice_service.dart';
import 'package:url_launcher/url_launcher.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final VoiceService _voice = VoiceService();
  bool _listening = false;
  String _lastWords = '';
  String _assistantText = 'Hi, I am your assistant. Tap mic and speak!';

  @override
  void initState() {
    super.initState();
    _voice.initSpeech();
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  void _startStopListening() async {
    if (!_listening) {
      bool available = await _voice.initSpeech();
      if (available) {
        setState(() => _listening = true);
        await _voice.startListening((result) {
          setState(() => _lastWords = result);
        });
      }
    } else {
      await _voice.stopListening();
      setState(() => _listening = false);
      _handleCommand(_lastWords);
    }
  }

  // Very simple command parser — extend this to add more actions.
  Future<void> _handleCommand(String text) async {
    if (text.trim().isEmpty) return;
    String lower = text.toLowerCase();
    String response = 'Sorry, I did not understand.';

    if (lower.contains('search') || lower.contains('google')) {
      // extract search query
      final q = lower.replaceAll(RegExp(r'(search|google)'), '').trim();
      if (q.isNotEmpty) {
        final url = Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(q)}');
        if (await canLaunchUrl(url)) await launchUrl(url, mode: LaunchMode.externalApplication);
        response = 'Searching Google for $q';
      } else {
        response = 'What do you want me to search?';
      }
    } else if (lower.contains('play music') || lower.contains('play song')) {
      response = 'Opening YouTube music for you.';
      final url = Uri.parse('https://music.youtube.com/');
      if (await canLaunchUrl(url)) await launchUrl(url, mode: LaunchMode.externalApplication);
    } else if (lower.contains('time') || lower.contains('what time')) {
      final now = DateTime.now();
      response = 'Current time is ${now.hour}:${now.minute.toString().padLeft(2,'0')}';
    } else if (lower.contains('hello') || lower.contains('hi')) {
      response = 'Hello! How can I help you today?';
    }

    setState(() {
      _assistantText = response;
      _lastWords = '';
    });

    await _voice.speak(response);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: ListTile(
                title: const Text('Assistant'),
                subtitle: Text(_assistantText),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                title: const Text('You said:'),
                subtitle: Text(_lastWords.isEmpty ? '—' : _lastWords),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FloatingActionButton.large(
                  onPressed: _startStopListening,
                  child: Icon(_listening ? Icons.mic : Icons.mic_none),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
