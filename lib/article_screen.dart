import 'dart:io';
import 'package:flutter/material.dart';
// New: import the home_widget package.
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'news_data.dart';

class ArticleScreen extends StatefulWidget {
  final NewsArticle article;

  const ArticleScreen({super.key, required this.article});

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  // New: add this GlobalKey
  final _globalKey = GlobalKey();
  String? imagePath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.article.title),
        titleTextStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.black,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report),
            tooltip: 'Debug prefs & image',
            onPressed: () async {
              final report = await _debugPrefsAndFile();
              if (!mounted) return;
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Widget debug'),
                  content: SingleChildScrollView(child: Text(report)),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      // New: add this FloatingActionButton
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (_globalKey.currentContext != null) {
            final logicalSize = _globalKey.currentContext!.size ?? const Size(200, 200);
            var path = await HomeWidget.renderFlutterWidget(
              const LineChart(),
              key: 'filename',
              logicalSize: logicalSize,
              pixelRatio: MediaQuery.of(_globalKey.currentContext!).devicePixelRatio,
            );
            setState(() {
              imagePath = path as String?;
            });
            // Show debug snackbar with returned path
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved image: ${imagePath ?? "none"}')));
            // Persist filename in SharedPreferences as a fallback for native code
            if (imagePath != null) {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('filename', imagePath!);
              // also save with flutter. prefix which some implementations use
              await prefs.setString('flutter.filename', imagePath!);
              // Also inform HomeWidget plugin of the filename so native code can read it.
              try {
                await HomeWidget.saveWidgetData('filename', imagePath);
                await HomeWidget.updateWidget();
              } catch (e) {
                // ignore if plugin API differs
              }
            }
          }
          // Update the headline text in shared prefs (existing function)
          updateHeadline(widget.article);
        },
        label: const Text('Update Homescreen'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Text(
            widget.article.description,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 20.0),
          Text(widget.article.articleText!),
          const SizedBox(height: 20.0),
          Center(
            // New: Add this key
            key: _globalKey,
            child: const LineChart(),
          ),
          const SizedBox(height: 20.0),
          Text(widget.article.articleText!),
        ],
      ),
    );
  }

  // Read SharedPreferences keys (with and without flutter. prefix) and check image file existence.
  Future<String> _debugPrefsAndFile() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = {
      'headline_title': prefs.getString('headline_title'),
      'headline_description': prefs.getString('headline_description'),
      'filename': prefs.getString('filename'),
      'flutter.headline_title': prefs.getString('flutter.headline_title'),
      'flutter.headline_description': prefs.getString('flutter.headline_description'),
      'flutter.filename': prefs.getString('flutter.filename'),
    };

    final buffer = StringBuffer();
    buffer.writeln('SharedPreferences:');
    keys.forEach((k, v) => buffer.writeln('  $k: ${v ?? '<null>'}'));

    // Check file existence for whichever filename exists
    String? filename = keys['filename'] ?? keys['flutter.filename'];
    if (filename != null) {
      try {
        final f = File(filename);
        final exists = await f.exists();
        buffer.writeln('\nFile check:');
        buffer.writeln('  path: $filename');
        buffer.writeln('  exists: $exists');
      } catch (e) {
        buffer.writeln('\nFile check failed: ${e.toString()}');
      }
    } else {
      buffer.writeln('\nFile check: no filename saved');
    }

    final report = buffer.toString();
    // Also print to console for logcat
    debugPrint(report);
    return report;
  }

  // Save headline and description for the native widget and trigger an update.
  Future<void> updateHeadline(NewsArticle article) async {
    try {
      await HomeWidget.saveWidgetData('headline_title', article.title);
      await HomeWidget.saveWidgetData('headline_description', article.description);
    } catch (e) {
      // ignore if plugin has different API
    }

    // Also write the values into SharedPreferences as a reliable fallback
    try {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('headline_title', article.title);
  await prefs.setString('headline_description', article.description);
  // also save prefixed keys used by FlutterSharedPreferences
  await prefs.setString('flutter.headline_title', article.title);
  await prefs.setString('flutter.headline_description', article.description);
    } catch (e) {
      // ignore
    }

    // Try to instruct the native side to update the widget
    try {
      await HomeWidget.updateWidget();
    } catch (e) {
      // ignore
    }
  }
}

class LineChart extends StatelessWidget {
  const LineChart({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: LineChartPainter(),
      child: const SizedBox(height: 200, width: 200),
    );
  }
}

class LineChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final axisPaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final dataPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final markingLinePaint = Paint()
      ..color = Colors.red
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final mockDataPoints = [
      const Offset(15, 155),
      const Offset(20, 133),
      const Offset(34, 125),
      const Offset(40, 105),
      const Offset(70, 85),
      const Offset(80, 95),
      const Offset(90, 60),
      const Offset(120, 54),
      const Offset(160, 60),
      const Offset(200, -10),
    ];

    final axis = Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height);

    final markingLine = Path()
      ..moveTo(-10, 50)
      ..lineTo(size.width + 10, 50);

    final data = Path()..moveTo(1, 180);

    for (var dataPoint in mockDataPoints) {
      data.lineTo(dataPoint.dx, dataPoint.dy);
    }

    canvas.drawPath(axis, axisPaint);
    canvas.drawPath(data, dataPaint);
    canvas.drawPath(markingLine, markingLinePaint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
