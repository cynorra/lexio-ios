import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

const _bannerId = 'ca-app-pub-4674211063760769/1598218661';

/// AdMob banner, after consent where the law requires it.
class Ads {
  static final ready = ValueNotifier(false);
  static bool privacyOptionsRequired = false;

  static Future<void> initialize() async {
    try {
      final done = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
          done.complete();
        },
        (_) => done.complete(),
      );
      await done.future;
      privacyOptionsRequired = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      await MobileAds.instance.initialize();
      ready.value = true;
    } catch (e) {
      debugPrint('Ads unavailable: $e');
    }
  }

  static void showPrivacyOptions() => ConsentForm.showPrivacyOptionsForm((_) {});
}

class BannerSlot extends StatefulWidget {
  const BannerSlot({super.key});
  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_load);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    if (!mounted || !Ads.ready.value || _ad != null) return;
    _ad = BannerAd(
      adUnitId: _bannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded
      ? SafeArea(top: false, child: Center(heightFactor: 1, child: SizedBox(width: 320, height: 50, child: AdWidget(ad: _ad!))))
      : const SizedBox.shrink();
}
