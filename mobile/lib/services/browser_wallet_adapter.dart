import 'browser_wallet_adapter_base.dart';
import 'browser_wallet_adapter_stub.dart'
    if (dart.library.html) 'browser_wallet_adapter_web.dart'
    as impl;

BrowserWalletAdapter createBrowserWalletAdapter() =>
    impl.createBrowserWalletAdapter();
