import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

// নিজের সার্ভারের media.json-এর লিংক এখানে দিন; ফাঁকা থাকলে অ্যাপের ভেতরের তালিকা চলবে
const listUrl = '';

void main() => runApp(MaterialApp(
      title: 'আদুরী মিউজিক',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFC2185B), brightness: Brightness.dark),
      home: const Home(),
    ));

Future<List> loadMedia() async {
  if (listUrl.isEmpty) return jsonDecode(await rootBundle.loadString('media.json'));
  final res = await http.get(Uri.parse(listUrl)).timeout(const Duration(seconds: 15));
  if (res.statusCode != 200) throw Exception();
  return jsonDecode(utf8.decode(res.bodyBytes));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<List> media = loadMedia();
  String query = '';

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('আদুরী মিউজিক'),
            bottom: const TabBar(tabs: [Tab(text: 'অডিও'), Tab(text: 'ভিডিও')]),
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(hintText: 'খুঁজুন', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => query = v.toLowerCase()),
              ),
            ),
            Expanded(
              child: FutureBuilder<List>(
                future: media,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(
                      child: FilledButton(
                        onPressed: () => setState(() => media = loadMedia()),
                        child: const Text('তালিকা আসেনি। আবার চেষ্টা করুন'),
                      ),
                    );
                  }
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  return TabBarView(children: [
                    for (final type in ['audio', 'video']) list(snap.data!, type),
                  ]);
                },
              ),
            ),
          ]),
        ),
      );

  Widget list(List all, String type) {
    final items = all
        .where((m) => m['type'] == type && (m['title'] as String).toLowerCase().contains(query))
        .toList();
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) => ListTile(
        leading: Icon(type == 'audio' ? Icons.music_note : Icons.movie),
        title: Text(items[i]['title']),
        trailing: const Icon(Icons.play_arrow),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Player(items, i))),
      ),
    );
  }
}

class Player extends StatefulWidget {
  const Player(this.items, this.start, {super.key});
  final List items;
  final int start;
  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  late int index = widget.start;
  VideoPlayerController? c;

  @override
  void initState() {
    super.initState();
    open(index);
  }

  Future<void> open(int i) async {
    final old = c;
    final next = VideoPlayerController.networkUrl(Uri.parse(widget.items[i]['url']));
    setState(() {
      index = i;
      c = next;
    });
    await old?.dispose();
    try {
      await next.initialize();
      if (mounted && c == next) await next.play();
    } catch (_) {
      if (mounted && c == next) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('চালানো যাচ্ছে না। ইন্টারনেট দেখুন।')));
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[index];
    final p = c!;
    return Scaffold(
      appBar: AppBar(title: Text(item['title'])),
      body: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (!p.value.isInitialized)
          const CircularProgressIndicator()
        else if (item['type'] == 'video')
          Flexible(child: AspectRatio(aspectRatio: p.value.aspectRatio, child: VideoPlayer(p)))
        else
          const Icon(Icons.album, size: 200),
        const SizedBox(height: 24),
        VideoProgressIndicator(p, allowScrubbing: true, padding: const EdgeInsets.all(16)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(iconSize: 40, icon: const Icon(Icons.skip_previous), onPressed: index > 0 ? () => open(index - 1) : null),
          ValueListenableBuilder(
            valueListenable: p,
            builder: (_, v, __) => IconButton(
              iconSize: 64,
              icon: Icon(v.isPlaying ? Icons.pause_circle : Icons.play_circle),
              onPressed: () => v.isPlaying ? p.pause() : p.play(),
            ),
          ),
          IconButton(iconSize: 40, icon: const Icon(Icons.skip_next), onPressed: index < widget.items.length - 1 ? () => open(index + 1) : null),
        ]),
      ]),
    );
  }
}
