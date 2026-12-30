import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../theme/masto_theme.dart';

/// قارئ QR موحّد ومستقر لجميع شاشات التطبيق (الدرفلة، المسح السريع، شاشة QR):
/// - يدير دورة حياة MobileScannerController بأمان (إيقاف قبل التحرير لمنع قفل الكاميرا).
/// - يدعم الفلاش وتبديل الكاميرا الأمامية/الخلفية.
/// - يعرض رسالة خطأ عربية واضحة مع تفاصيل الخطأ الحقيقي وزر «إعادة المحاولة».
class MastoQrScannerView extends StatefulWidget {
  const MastoQrScannerView({
    super.key,
    required this.onDetect,
    this.height = 220,
    this.formats = const [
      BarcodeFormat.qrCode,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.ean13,
    ],
  });

  final void Function(String rawCode) onDetect;
  final double height;
  final List<BarcodeFormat> formats;

  @override
  State<MastoQrScannerView> createState() => _MastoQrScannerViewState();
}

class _MastoQrScannerViewState extends State<MastoQrScannerView> with WidgetsBindingObserver {
  late MobileScannerController _controller;
  bool _torchOn = false;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = _createController();
  }

  MobileScannerController _createController() {
    return MobileScannerController(
      facing: CameraFacing.back,
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: widget.formats,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      _controller.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _restartCamera() async {
    try {
      await _controller.stop();
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    try {
      await _controller.start();
    } catch (_) {
      final old = _controller;
      setState(() {
        _torchOn = false;
        _controller = _createController();
      });
      await old.dispose();
    }
  }

  String _friendlyError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'تم رفض صلاحية الكاميرا.\nيرجى السماح بالوصول للكاميرا من إعدادات الهاتف.';
      case MobileScannerErrorCode.unsupported:
        return 'الكاميرا غير مدعومة أو غير متوفرة على هذا الجهاز.';
      case MobileScannerErrorCode.controllerAlreadyInitialized:
        return 'الكاميرا قيد التشغيل بالفعل — اضغط إعادة المحاولة.';
      default:
        final detail = error.errorDetails?.message;
        return detail != null && detail.trim().isNotEmpty
            ? 'تعذّر تشغيل الكاميرا:\n$detail'
            : 'تعذّر تشغيل الكاميرا (${error.errorCode.name}).\nتأكد من صلاحية الكاميرا وأعد المحاولة.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MastoColors.primary, width: 2),
      ),
      child: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (_handled) return;
              for (final b in capture.barcodes) {
                final raw = b.rawValue?.trim();
                if (raw != null && raw.isNotEmpty) {
                  _handled = true;
                  widget.onDetect(raw);
                  break;
                }
              }
            },
            errorBuilder: (_, error, __) => Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off_rounded, color: MastoColors.danger, size: 32),
                    const SizedBox(height: 6),
                    Text(
                      _friendlyError(error),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: MastoColors.primary,
                        side: const BorderSide(color: MastoColors.primary),
                        minimumSize: const Size(0, 34),
                      ),
                      onPressed: _restartCamera,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('إعادة المحاولة', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: widget.height * 0.62,
                height: widget.height * 0.62,
                decoration: BoxDecoration(
                  border: Border.all(color: MastoColors.primary, width: 2.2),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 8,
            right: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                  tooltip: 'الفلاش',
                  onPressed: () async {
                    try {
                      await _controller.toggleTorch();
                      if (mounted) setState(() => _torchOn = !_torchOn);
                    } catch (_) {}
                  },
                  icon: Icon(_torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded, size: 18),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                  tooltip: 'تبديل الكاميرا',
                  onPressed: () async {
                    try {
                      await _controller.switchCamera();
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.cameraswitch_rounded, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
