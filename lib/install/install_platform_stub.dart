// Android app and tests: not a browser, so no install guide.
import 'install_info.dart';

InstallInfo detectInstallInfo() => InstallInfo.none;

InstallStore createInstallStore() => MemoryInstallStore();
