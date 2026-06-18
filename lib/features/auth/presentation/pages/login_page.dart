import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/glass.dart';
import '../../../../core/widgets/motion.dart';
import '../bloc/auth_bloc.dart';
import 'auth_brand.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      AuthSignInEvent(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          SafeArea(
            child: BlocConsumer<AuthBloc, AuthState>(
              listener: (context, state) {
                if (state.status == AuthStatus.error) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          state.errorMessage ?? AppStrings.somethingWentWrong,
                        ),
                      ),
                    );
                }
              },
              builder: (context, state) {
                final loading = state.status == AuthStatus.loading;
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 32,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FadeSlideIn(child: AuthBrand()),
                          const SizedBox(height: 36),
                          FadeSlideIn(
                            delay: AppMotion.fast,
                            child: Text(
                              AppStrings.welcomeBack,
                              style: AppTypography.displayLarge(c.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 120),
                            child: Text(
                              AppStrings.signInSubtitle,
                              style: AppTypography.body(c.textSecondary),
                            ),
                          ),
                          const SizedBox(height: 36),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 180),
                            child: AppTextField(
                              controller: _emailCtrl,
                              label: AppStrings.emailLabel,
                              hint: AppStrings.emailHint,
                              icon: Icons.alternate_email_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: Validators.email,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 240),
                            child: AppTextField(
                              controller: _passwordCtrl,
                              label: AppStrings.passwordLabel,
                              hint: AppStrings.passwordHint,
                              icon: Icons.lock_outline_rounded,
                              obscure: true,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return AppStrings.passwordRequired;
                                }
                                if (v.length < 6) return AppStrings.minSixChars;
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: 32),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 300),
                            child: PrimaryButton(
                              label: AppStrings.signInCta,
                              isLoading: loading,
                              onTap: _submit,
                            ),
                          ),
                          const SizedBox(height: 24),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 360),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    AppStrings.noAccountPrompt,
                                    style: AppTypography.body(c.textSecondary),
                                  ),
                                  GestureDetector(
                                    onTap: () => context.push(AppRoutes.signup),
                                    child: Text(
                                      AppStrings.signUpLink,
                                      style: AppTypography.bodyStrong(c.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
