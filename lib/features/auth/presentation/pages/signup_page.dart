import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/glass.dart';
import '../../../../core/widgets/motion.dart';
import '../bloc/auth_bloc.dart';
import 'auth_brand.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      AuthSignUpEvent(
        name: _nameCtrl.text.trim(),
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
                          Row(
                            children: [
                              _BackButton(onTap: () => context.pop()),
                              const SizedBox(width: 14),
                              const Expanded(child: AuthBrand()),
                            ],
                          ),
                          const SizedBox(height: 32),
                          FadeSlideIn(
                            delay: AppMotion.fast,
                            child: Text(
                              AppStrings.createAccount,
                              style: AppTypography.displayLarge(c.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 120),
                            child: Text(
                              AppStrings.signUpSubtitle,
                              style: AppTypography.body(c.textSecondary),
                            ),
                          ),
                          const SizedBox(height: 32),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 160),
                            child: AppTextField(
                              controller: _nameCtrl,
                              label: AppStrings.nameLabel,
                              hint: AppStrings.nameHint,
                              icon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.name,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return AppStrings.nameRequired;
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 200),
                            child: AppTextField(
                              controller: _emailCtrl,
                              label: AppStrings.emailLabel,
                              hint: AppStrings.emailHint,
                              icon: Icons.alternate_email_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: Validators.email,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 240),
                            child: AppTextField(
                              controller: _passwordCtrl,
                              label: AppStrings.passwordLabel,
                              hint: AppStrings.minCharsHint,
                              icon: Icons.lock_outline_rounded,
                              obscure: true,
                              validator: (v) {
                                if (v == null || v.length < 6) {
                                  return AppStrings.minSixChars;
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 280),
                            child: AppTextField(
                              controller: _confirmCtrl,
                              label: AppStrings.confirmPasswordLabel,
                              hint: AppStrings.confirmPasswordHint,
                              icon: Icons.lock_outline_rounded,
                              obscure: true,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              validator: (v) {
                                if (v != _passwordCtrl.text) {
                                  return AppStrings.passwordsDontMatch;
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: 32),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 320),
                            child: PrimaryButton(
                              label: AppStrings.createAccountCta,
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
                                    AppStrings.haveAccountPrompt,
                                    style: AppTypography.body(c.textSecondary),
                                  ),
                                  GestureDetector(
                                    onTap: () => context.pop(),
                                    child: Text(
                                      AppStrings.signInLink,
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

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      label: AppStrings.back,
      child: Material(
        color: c.surfaceAlt,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: c.border),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              color: c.textPrimary,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}
