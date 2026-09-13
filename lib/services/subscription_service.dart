import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة الوصول إلى التطبيق (تُستخدم للبوّابة وشاشة الاشتراك).
enum AccessState {
  /// ضمن فترة التجربة المجانية (10 أيام من أول تشغيل).
  trial,

  /// اشتراك فعّال مدفوع من قوقل بلاي.
  subscribed,

  /// انتهت التجربة ولا اشتراك فعّال ⇒ يُطلَب الاشتراك (تبقى البيانات محفوظة).
  expired,
}

/// إدارة الوصول عبر **اشتراكات قوقل بلاي** مع **تجربة مجانية 10 أيام**.
///
/// النموذج:
/// - عند أول تشغيل تبدأ تجربة مجانية 10 أيام (محليًّا) — التطبيق مفتوح بالكامل.
/// - بعد انتهائها يلزم اشتراك فعّال (شهري/نصف سنوي/سنوي) من قوقل بلاي.
/// - التفعيل آليّ: بمجرّد إتمام الدفع يصل التحديث عبر تيّار المشتريات فيُفتح فورًا.
/// - عند انتهاء الاشتراك يتوقّف الوصول **مع الاحتفاظ بكل البيانات** ويُطلَب التجديد.
///
/// التحقّق من الاشتراك يتمّ على جهاز المستخدم عبر قناة الفوترة (restorePurchases
/// تُعيد بثّ الاشتراكات المملوكة الفعّالة). تُخزَّن آخر حالة معروفة محليًّا كي
/// يعمل التطبيق دون إنترنت بين عمليات التحقّق.
class SubscriptionService {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  // مدّة التجربة المجانية.
  static const int trialDays = 10;

  // معرّفات منتجات الاشتراك في قوقل بلاي (يجب أن تطابق ما يُنشأ في Play Console).
  static const String monthlyId = 'alerts_sub_monthly';
  static const String semiAnnualId = 'alerts_sub_semiannual';
  static const String yearlyId = 'alerts_sub_yearly';
  static const Set<String> _productIds = {monthlyId, semiAnnualId, yearlyId};

  static const _kFirstLaunch = 'sub_first_launch_ms';
  static const _kSubActive = 'sub_active_cached';
  static const _kLastCheck = 'sub_last_check_ms';
  static const _kOwnerUnlock = 'owner_unlocked';

  // فتح المالك: بصمة SHA-256 لرمز المطوّر (لا يُخزَّن الرمز نفسه في التطبيق).
  // يمنح وصولًا دائمًا دون اشتراك — للمطوّر والمختبِرين وأجهزة بلا قوقل بلاي.
  static const String _ownerHash =
      '6eb2ab89bbde49045dfd09b6352202e12537a895c7427e91ac81a4889daa7737';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  Timer? _restoreFinalize;

  /// تُعلِم المستمعين (البوّابة) بأي تغيّر في حالة الوصول.
  final ValueNotifier<AccessState> access =
      ValueNotifier<AccessState>(AccessState.trial);

  /// منتجات الاشتراك المتاحة للعرض في شاشة الاشتراك (بأسعارها المحليّة من بلاي).
  final ValueNotifier<List<ProductDetails>> products =
      ValueNotifier<List<ProductDetails>>(const []);

  /// هل قناة الفوترة متاحة على هذا الجهاز؟ (Play Services موجودة).
  bool storeAvailable = false;

  int _firstLaunchMs = 0;
  bool _subActiveCached = false;
  bool _sawActiveSub = false; // رُصد اشتراك فعّال خلال آخر استرجاع؟
  bool _ownerUnlocked = false; // فُتح بواسطة رمز المطوّر ⇒ وصول دائم.

  /// هل التطبيق مفتوح دائمًا بواسطة رمز المالك؟
  bool get isOwnerUnlocked => _ownerUnlocked;

  /// أيام التجربة المتبقّية (0 إن انتهت).
  int get trialDaysLeft {
    if (_firstLaunchMs == 0) return trialDays;
    final end = _firstLaunchMs + trialDays * 86400000;
    final left = ((end - DateTime.now().millisecondsSinceEpoch) / 86400000).ceil();
    return left < 0 ? 0 : left;
  }

  bool get _trialActive {
    if (_firstLaunchMs == 0) return true;
    final end = _firstLaunchMs + trialDays * 86400000;
    return DateTime.now().millisecondsSinceEpoch < end;
  }

  /// هل الوصول مسموح الآن؟ (تجربة سارية أو اشتراك فعّال).
  bool get hasAccess => _subActiveCached || _trialActive;

  AccessState _compute() {
    if (_ownerUnlocked || _subActiveCached) return AccessState.subscribed;
    if (_trialActive) return AccessState.trial;
    return AccessState.expired;
  }

  /// محاولة فتح التطبيق برمز المالك. يعيد true عند نجاح الرمز (وصول دائم).
  Future<bool> ownerUnlock(String code) async {
    final hash = sha256.convert(utf8.encode(code.trim())).toString();
    if (hash != _ownerHash) return false;
    await grantOwnerAccess();
    return true;
  }

  /// فتح طارئ مباشر (بلا رمز) — يُستدعى من «ضغطة الطوارئ ١٥ ثانية». وصول دائم.
  Future<void> grantOwnerAccess() async {
    _ownerUnlocked = true;
    _publish();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOwnerUnlock, true);
  }

  void _publish() => access.value = _compute();

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _firstLaunchMs = prefs.getInt(_kFirstLaunch) ?? 0;
    if (_firstLaunchMs == 0) {
      _firstLaunchMs = DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt(_kFirstLaunch, _firstLaunchMs);
    }
    _subActiveCached = prefs.getBool(_kSubActive) ?? false;
    _ownerUnlocked = prefs.getBool(_kOwnerUnlock) ?? false;
    _publish();

    // مهمّ: **لا** ننتظر قناة الفوترة هنا — مكالمات قوقل بلاي قد تتأخّر أو تتعلّق
    // على بعض الأجهزة (هواوي…) فتُجمِّد إقلاع التطبيق. نُشغّلها في الخلفية بمهلات
    // زمنيّة، وتُحدَّث حالة الوصول عند اكتمالها. الإقلاع لا يُحجَب أبدًا.
    unawaited(_setupBilling());
  }

  /// إعداد قناة الفوترة في الخلفية (بمهلات) — يُستدعى مرّة عند الإقلاع.
  Future<void> _setupBilling() async {
    try {
      storeAvailable = await _iap
          .isAvailable()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
    } catch (_) {
      storeAvailable = false;
    }
    if (!storeAvailable) return;

    _purchaseSub ??= _iap.purchaseStream.listen(
      _onPurchases,
      onError: (_) {/* لا تُعطّل التطبيق */},
    );

    await _loadProducts();
    await refresh();
  }

  Future<void> _loadProducts() async {
    try {
      final resp = await _iap
          .queryProductDetails(_productIds)
          .timeout(const Duration(seconds: 8));
      if (resp.productDetails.isNotEmpty) {
        products.value = resp.productDetails;
      }
    } catch (_) {/* نتجاهل — تبقى القائمة كما هي */}
  }

  /// يُعيد التحقّق من حالة الاشتراك عبر قناة الفوترة (يُستدعى عند الإقلاع والعودة
  /// للواجهة). يضبط حارسًا: إن لم يُرصد اشتراك فعّال خلال مهلة قصيرة اعتُبر
  /// المستخدم غير مشترك (انتهى) — مع بقاء آخر حالة محفوظة عند تعذّر الاتصال.
  Future<void> refresh() async {
    if (!storeAvailable) return;
    _sawActiveSub = false;
    try {
      await _iap.restorePurchases().timeout(const Duration(seconds: 8));
    } catch (_) {
      return; // تعذّر الاسترجاع (غالبًا دون إنترنت/تعلّق) ⇒ أبقِ الحالة المخزّنة.
    }
    _restoreFinalize?.cancel();
    _restoreFinalize = Timer(const Duration(seconds: 8), () {
      // اكتمل الاسترجاع ولم يظهر اشتراك فعّال ⇒ انتهى الاشتراك.
      if (!_sawActiveSub && _subActiveCached) {
        _setSubActive(false);
      }
    });
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (_productIds.contains(p.productID)) {
            _sawActiveSub = true;
            _setSubActive(true);
          }
          break;
        case PurchaseStatus.error:
        case PurchaseStatus.canceled:
          break;
        case PurchaseStatus.pending:
          break;
      }
      // يجب إتمام كل عملية معلّقة وإلّا يستردّها قوقل تلقائيًّا.
      if (p.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(p);
        } catch (_) {}
      }
    }
  }

  Future<void> _setSubActive(bool active) async {
    _subActiveCached = active;
    _publish();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSubActive, active);
    await prefs.setInt(_kLastCheck, DateTime.now().millisecondsSinceEpoch);
  }

  /// يبدأ عملية شراء اشتراك. التفعيل يصل آليًّا عبر [_onPurchases] بعد الدفع.
  Future<bool> subscribe(ProductDetails product) async {
    if (!storeAvailable) return false;
    try {
      final param = PurchaseParam(productDetails: product);
      // الاشتراكات تُشترى عبر buyNonConsumable في in_app_purchase.
      return await _iap.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      return false;
    }
  }

  /// استعادة اشتراك سابق يدويًّا (زر «استعادة المشتريات»).
  Future<void> restore() => refresh();

  void dispose() {
    _restoreFinalize?.cancel();
    _purchaseSub?.cancel();
  }
}
