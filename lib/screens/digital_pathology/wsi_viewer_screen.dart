import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path/path.dart' as path;

/// WSI Viewer Screen - Displays Whole Slide Images with pan/zoom capabilities
class WSIViewerScreen extends StatefulWidget {
  final String wsiPath;
  final String? slideId;
  final Map<String, dynamic>? wsiMetadata;

  const WSIViewerScreen({
    super.key,
    required this.wsiPath,
    this.slideId,
    this.wsiMetadata,
  });

  @override
  State<WSIViewerScreen> createState() => _WSIViewerScreenState();
}

class _WSIViewerScreenState extends State<WSIViewerScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String? _errorMessage;
  bool _useWebView = false;

  @override
  void initState() {
    super.initState();
    _initializeViewer();
  }

  Future<void> _initializeViewer() async {
    try {
      // Check if path is a URL
      if (widget.wsiPath.startsWith('http://') || 
          widget.wsiPath.startsWith('https://')) {
        _useWebView = true;
        _setupWebView(widget.wsiPath);
        return;
      }

      // Check if file exists locally
      final file = File(widget.wsiPath);
      if (await file.exists()) {
        // For local files, we'll use OpenSeadragon via webview
        _useWebView = true;
        await _setupLocalFileViewer(file);
      } else {
        // File doesn't exist - try to open externally or show error
        setState(() {
          _errorMessage = 'WSI file not found at: ${widget.wsiPath}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading WSI: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _setupLocalFileViewer(File file) async {
    // Create HTML content with OpenSeadragon
    final htmlContent = _generateOpenSeadragonHTML(file.path);
    
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() => _isLoading = true);
          },
          onPageFinished: (String url) {
            setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            setState(() {
              _errorMessage = 'Error loading viewer: ${error.description}';
              _isLoading = false;
            });
          },
        ),
      )
      ..loadHtmlString(htmlContent, baseUrl: 'file://${file.parent.path}/');

    setState(() => _isLoading = false);
  }

  void _setupWebView(String url) {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() => _isLoading = true);
          },
          onPageFinished: (String url) {
            setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            setState(() {
              _errorMessage = 'Error loading WSI: ${error.description}';
              _isLoading = false;
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(url));
  }

  String _generateOpenSeadragonHTML(String filePath) {
    // Get file extension to determine viewer type
    final ext = path.extension(filePath).toLowerCase();
    final fileName = path.basename(filePath);
    
    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>WSI Viewer</title>
    <script src="https://cdn.jsdelivr.net/npm/openseadragon@4.1.0/build/openseadragon/openseadragon.min.js"></script>
    <style>
        body {
            margin: 0;
            padding: 0;
            overflow: hidden;
            background: #000;
        }
        #viewer {
            width: 100vw;
            height: 100vh;
        }
        .info-panel {
            position: absolute;
            top: 10px;
            left: 10px;
            background: rgba(0, 0, 0, 0.7);
            color: white;
            padding: 10px;
            border-radius: 5px;
            font-family: Arial, sans-serif;
            font-size: 12px;
            z-index: 1000;
        }
    </style>
</head>
<body>
    <div class="info-panel">
        <div><strong>File:</strong> $fileName</div>
        <div><strong>Format:</strong> ${ext.toUpperCase()}</div>
        <div><strong>Note:</strong> For full WSI support, use external viewer or web server</div>
    </div>
    <div id="viewer"></div>
    <script>
        var viewer = OpenSeadragon({
            id: "viewer",
            prefixUrl: "https://cdn.jsdelivr.net/npm/openseadragon@4.1.0/build/openseadragon/images/",
            tileSources: {
                type: 'image',
                url: 'file://$filePath'
            },
            showNavigationControl: true,
            showZoomControl: true,
            showHomeControl: true,
            showFullPageControl: true,
            showRotationControl: true,
            gestureSettingsMouse: {
                clickToZoom: true,
                dblClickToZoom: true,
                pinchToZoom: true,
                flickEnabled: true,
                flickMinVelocity: 0.2,
                flickMomentum: 0.1
            }
        });
        
        viewer.addHandler('open', function() {
            console.log('Image loaded');
        });
        
        viewer.addHandler('error', function(event) {
            console.error('Viewer error:', event);
            document.getElementById('viewer').innerHTML = 
                '<div style="color: white; text-align: center; padding: 50px;">' +
                '<h2>Unable to load WSI file</h2>' +
                '<p>WSI files require special handling. Please use an external viewer.</p>' +
                '<p>File: $fileName</p>' +
                '</div>';
        });
    </script>
</body>
</html>
    ''';
  }

  Future<void> _openInExternalViewer() async {
    try {
      final uri = widget.wsiPath.startsWith('http')
          ? Uri.parse(widget.wsiPath)
          : Uri.file(widget.wsiPath);
      
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cannot open file: ${widget.wsiPath}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          widget.slideId ?? 'WSI Viewer',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.black87,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            tooltip: 'Open in external viewer',
            onPressed: _openInExternalViewer,
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'WSI Information',
            onPressed: () => _showWSIInfo(context),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_errorMessage != null) {
      return _buildErrorView();
    }

    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Loading WSI viewer...',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
      );
    }

    if (_useWebView) {
      return WebViewWidget(controller: _controller);
    }

    return _buildErrorView();
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Unable to load WSI',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openInExternalViewer,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open in External Viewer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Close',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showWSIInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('WSI Information'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _InfoRow('Slide ID', widget.slideId ?? 'N/A'),
              _InfoRow('File Path', widget.wsiPath),
              if (widget.wsiMetadata != null) ...[
                const Divider(),
                _InfoRow(
                  'Magnification',
                  widget.wsiMetadata!['magnification']?.toString() ?? 'N/A',
                ),
                _InfoRow(
                  'Scanner ID',
                  widget.wsiMetadata!['scanner_id']?.toString() ?? 'N/A',
                ),
                _InfoRow(
                  'Focus Score',
                  widget.wsiMetadata!['focus_score']?.toString() ?? 'N/A',
                ),
                _InfoRow(
                  'QC Flags',
                  widget.wsiMetadata!['qc_flags']?.toString() ?? 'None',
                ),
                _InfoRow(
                  'Scan Date',
                  widget.wsiMetadata!['scan_date']?.toString() ?? 'N/A',
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
