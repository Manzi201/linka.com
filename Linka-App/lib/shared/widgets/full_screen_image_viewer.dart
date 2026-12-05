import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import 'package:gal/gal.dart';

class FullScreenImageViewer extends StatefulWidget {
  final String imageUrl;
  final String? title;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    this.title,
  });

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  bool _isDownloading = false;

  Future<void> _downloadImage() async {
    setState(() => _isDownloading = true);
    try {
      // Check permissions
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Permission denied to save to gallery')),
            );
          }
          return;
        }
      }

      final tempDir = await getTemporaryDirectory();
      // Try to get extension from URL or fallback to jpg
      String ext = '.jpg';
      try {
        final uri = Uri.parse(widget.imageUrl);
        final path = uri.path;
        if (path.contains('.')) {
          ext = path.substring(path.lastIndexOf('.'));
          // Clean up extension (remove query params if any)
          if (ext.contains('?')) ext = ext.split('?').first;
          if (ext.contains('&')) ext = ext.split('&').first;
        }
      } catch (_) {}

      final filePath =
          '${tempDir.path}/${DateTime.now().millisecondsSinceEpoch}$ext';
      await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
      )).download(widget.imageUrl, filePath);

      final downloadFile = File(filePath);
      if (await downloadFile.exists()) {
        await Gal.putImage(filePath);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Image saved to gallery')),
          );
        }
      } else {
        throw Exception('Downloaded file not found');
      }
    } catch (e) {
      debugPrint('Download error: $e');
      if (mounted) {
        String errorMsg = e.toString();
        if (errorMsg.contains('403')) errorMsg = 'Access Denied (403)';
        if (errorMsg.contains('404')) errorMsg = 'File not found (404)';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save image: $errorMsg')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _shareImage() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final path = '${tempDir.path}/shared_image.jpg';
      await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
      )).download(widget.imageUrl, path);
      await Share.shareXFiles([XFile(path)], text: widget.title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          if (_isDownloading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.download_rounded),
              onPressed: _downloadImage,
            ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: _shareImage,
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Hero(
            tag: widget.imageUrl,
            child: CachedNetworkImage(
              imageUrl: widget.imageUrl,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
              placeholder: (context, url) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              errorWidget: (context, url, error) => const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, color: Colors.white, size: 40),
                  SizedBox(height: 16),
                  Text('Failed to load image',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
