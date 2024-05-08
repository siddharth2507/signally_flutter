import 'dart:async';

import 'package:signalbyt/main.dart';

import '../utils/z_utils.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../pages/_app_navbar_page.dart';
import '../models/auth_user.dart';
import '../models_services/firebase_auth_service.dart';
import '../models_services/revenuecat_service.dart';

class AuthProvider with ChangeNotifier {
  AuthUser? _authUser;

  AuthUser? get authUser => _authUser;
  StreamSubscription<AuthUser>? _streamSubscriptionAuthUser;

  User? _user;

  Future init({bool isFresh = true}) async {
    _user = await FirebaseAuthService.getFirebaseUser();
    if (_user == null) return;

    Get.offAll(() => AppNavbarPage());
    FirebaseAuthService.updateAppVersionLastLogin();
    _setRevenueCatId();

    Stream<AuthUser>? streamAuthUser = FirebaseAuthService.streamAuthUser();
    _streamSubscriptionAuthUser = streamAuthUser?.listen((res) async {
      _authUser = res;
      notifyListeners();
    });

    notifyListeners();
    return _authUser;
  }

  Future initReload() async {
    _user = await FirebaseAuthService.getFirebaseUser();
    if (_user == null) return;

    _streamSubscriptionAuthUser?.cancel();
    Stream<AuthUser>? streamAuthUser = FirebaseAuthService.streamAuthUser();
    _streamSubscriptionAuthUser = streamAuthUser?.listen((res) async {
      _authUser = res;
      notifyListeners();
    });

    _setRevenueCatId();
    FirebaseAuthService.updateAppVersionLastLogin();

    return _authUser;
  }

  void cancleAllStreams() {
    _streamSubscriptionAuthUser?.cancel();
    _authUser = null;
    notifyListeners();
  }

  Future signOut() async {
    await FirebaseAuth.instance.signOut();
    _streamSubscriptionAuthUser?.cancel();
    _authUser = null;
    notifyListeners();
  }

/* ----------------------------- NOTE REVENUECAT ---------------------------- */
  EntitlementInfo? _entitlementInfo;

  EntitlementInfo? get entitlementInfo => _entitlementInfo;
  bool _isloadingRestorePurchases = false;

  bool get isloadingRestorePurchases => _isloadingRestorePurchases;

  List<Package> _packages = [];

  List<Package> get packages => _packages;

  bool _isLoadingEntitlementInfo = false;

  bool get isLoadingEntitlementInfo => _isLoadingEntitlementInfo;

  void _setRevenueCatId() async {
    try {
      await Purchases.logIn(_user!.uid);
      checkPurchasesStatus();

      Purchases.addCustomerInfoUpdateListener((customerInfo) {
        checkPurchasesStatus();
      });
    } catch (e) {
      print(e);
    }
  }

  void restorePurchases() async {
    try {
      _isloadingRestorePurchases = true;
      notifyListeners();

      await Purchases.restorePurchases();
      checkPurchasesStatus();
      await Future.delayed(Duration(seconds: 2));
      ZUtils.showToastSuccess(message: 'Restore Purchases Success');

      _isloadingRestorePurchases = false;
      notifyListeners();
    } catch (e) {
      checkPurchasesStatus();
      await ZUtils.showToastError(message: 'Restore Purchases Failed');
      _isloadingRestorePurchases = false;
      notifyListeners();
    }
  }

  void checkPurchasesStatus({bool getPackages = false}) async {
    _isLoadingEntitlementInfo = true;
    notifyListeners();

    if (getPackages) {
      _packages = await RevenueCatSevice.getPackages();
      print('CALLLED checkPurchasesStatus _packages ${_packages}');
    }

    isSubscriptionPackageLoad = (_packages.length > 0);

    CustomerInfo info = await Purchases.getCustomerInfo();

    List<EntitlementInfo> _entitlements =
        info.entitlements.active.values.toList();
    _entitlements
        .sort((a, b) => b.latestPurchaseDate.compareTo(a.latestPurchaseDate));
    if (_entitlements.isEmpty) _entitlementInfo = null;

    if (_entitlements.length >= 1) {
      _entitlementInfo = _entitlements[0];
      RevenueCatSevice.updateUserSub(_entitlementInfo!);
    }

    List<EntitlementInfo> _entitlementsAll =
        info.entitlements.all.values.toList();
    _entitlementsAll
        .sort((a, b) => b.latestPurchaseDate.compareTo(a.latestPurchaseDate));
    if (_entitlements.isEmpty && _entitlementsAll.isNotEmpty) {
      RevenueCatSevice.updateUserSub(_entitlementsAll[0]);
    }

    _isLoadingEntitlementInfo = false;
    notifyListeners();
  }

  checkIfStringContainsString(String string, String substring) {
    return string.toLowerCase().contains(substring.toLowerCase());
  }
}
