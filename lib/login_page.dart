import 'package:flutter/widgets.dart';
import 'auth_page.dart';
export 'auth_page.dart';

/// Wrapper kompatibilitas untuk halaman autentikasi tunggal [AuthPage].
class LoginPage extends StatelessWidget {
  final bool initialSignUp;

  const LoginPage({super.key, this.initialSignUp = false});

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      initialMode: initialSignUp ? AuthMode.register : AuthMode.welcome,
    );
  }
}
