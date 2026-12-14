import 'dart:io';

import 'package:circle_flags/circle_flags.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:motion/motion.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:zeeyou/data/staff.dart';
import 'package:zeeyou/env/env.dart';
import 'package:zeeyou/tools/change_language.dart';
import 'package:zeeyou/tools/text_input_decoration.dart';
import 'package:zeeyou/tools/user_manager.dart';
import 'package:zeeyou/widgets/decoration_circle.dart';
import 'package:zeeyou/widgets/user_image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zeeyou/widgets/zee_button.dart';
import 'package:zeeyou/l10n/app_localizations.dart';

final _firebase = FirebaseAuth.instance;

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.setCreatingAccount,
  });

  final void Function(bool value) setCreatingAccount;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();

  var _isLogin = false;
  var _enteredEmail = '';
  var _enteredPassword = '';
  var _enteredUserName = '';
  var _isAuthenticating = false;
  File? _selectedImage;
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _createAccountInFirebase(UserCredential userCredentials,
      String username, String userEmail, String userImageUrl) async {
    final userDocumentRef = FirebaseFirestore.instance
        .collection('users')
        .doc(userCredentials.user!.uid);

    await userDocumentRef.set({
      'username': username,
      'email': userEmail,
      'image_url': userImageUrl,
      'created_at': Timestamp.now(),
    });
    widget.setCreatingAccount(false);
    await userDocumentRef.collection('staff_chat').add({
      'text': staffChatWelcomeMessage,
      'createdAt': Timestamp.now(),
      'userId': Env.adminUid,
      'username': 'Antoine',
      'userImage': defaultUserImageUrl,
    });
  }

  void _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final isValid = _form.currentState!.validate();

    if (!isValid) {
      return;
    }

    _form.currentState!.save();

    try {
      setState(() {
        _isAuthenticating = true;
      });
      if (_isLogin) {
        await _firebase.signInWithEmailAndPassword(
          email: _enteredEmail,
          password: _enteredPassword,
        );
      } else {
        widget.setCreatingAccount(true);
        final userCredentials = await _firebase.createUserWithEmailAndPassword(
            email: _enteredEmail, password: _enteredPassword);

        String imageUrl = "https://picsum.photos/400/";
        if (_selectedImage != null) {
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('user_images')
              .child('${userCredentials.user!.uid}.jpg');

          await storageRef.putFile(_selectedImage!);
          imageUrl = await storageRef.getDownloadURL();
        }

        await _createAccountInFirebase(
            userCredentials, _enteredUserName, _enteredEmail, imageUrl);
      }
    } on FirebaseAuthException catch (error) {
      if (error.code == 'email-already-in-use') {
        // ...
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.message ?? l10n.failedToConnect)));
      }

      setState(() {
        _isAuthenticating = false;
      });
    }
  }

  void _showError(AppLocalizations l10n) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.failedToConnect)));
  }

  void _signInWithGoogle(AppLocalizations l10n) async {
    try {
      final gUser = await GoogleSignIn.instance.authenticate();
      final credential =
          GoogleAuthProvider.credential(idToken: gUser.authentication.idToken);
      final userCredentials = await _firebase.signInWithCredential(credential);

      final userDocument = await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredentials.user!.uid)
          .get();
      if (userDocument.data() == null) {
        await _createAccountInFirebase(
            userCredentials,
            gUser.displayName ?? gUser.email.split('@')[0],
            gUser.email,
            gUser.photoUrl ?? "https://picsum.photos/400/");
      }
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) _showError(l10n);
    } catch (e) {
      _showError(l10n);
    }
  }

  void _resetPassword(AppLocalizations l10n) async {
    final email = _emailController.text.trim();
    ScaffoldMessenger.of(context).clearSnackBars();
    if (!email.contains('@')) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.validEmailPlease)));
      return;
    }
    try {
      await _firebase.sendPasswordResetEmail(email: email);
    } catch (_) {
      // same message either way: don't reveal whether an account exists
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.resetEmailSent)));
  }

  void _signInWithApple(AppLocalizations l10n) async {
    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      if (appleCredential.identityToken == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.failedToConnect)));
        }
        return;
      }
      final AppleFullPersonName fullAppleName = AppleFullPersonName(
        givenName: appleCredential.givenName,
        familyName: appleCredential.familyName,
      );
      final AuthCredential credential = AppleAuthProvider.credentialWithIDToken(
        appleCredential.identityToken!,
        generateNonce(),
        fullAppleName,
      );

      final userCredentials = await _firebase.signInWithCredential(credential);

      final userDocumentRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userCredentials.user!.uid);

      final userDocument = await userDocumentRef.get();
      if (userDocument.data() == null) {
        await _createAccountInFirebase(
            userCredentials,
            fullAppleName.toString(),
            appleCredential.email ?? "noemail",
            "https://picsum.photos/400/");
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.failedToConnect)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      body: Stack(
        clipBehavior: Clip.antiAliasWithSaveLayer,
        children: [
          const Positioned(
            top: 150,
            left: -100,
            child: DecorationCircle(),
          ),
          Positioned(
            top: screenSize.height - 200 - 40,
            right: -50,
            child: const DecorationCircle(),
          ),
          Positioned.fill(
            top: 80,
            child: Align(
              alignment: Alignment.topCenter,
              child: Text(_isLogin ? l10n.connection : l10n.createAccount,
                  style: Theme.of(context)
                      .textTheme
                      .headlineLarge!
                      .copyWith(color: Colors.black87)),
            ),
          ),
          Positioned(
              top: screenSize.height - 50 - 20,
              left: 15,
              child: GestureDetector(
                  onTap: () => changeLanguage(context),
                  child: CircleFlag(getCountryCodeFromLocale(
                      Localizations.localeOf(context).languageCode)))),
          Center(
            child: SingleChildScrollView(
              child: Container(
                margin: const EdgeInsets.only(
                  left: 35,
                  right: 35,
                  top: 90,
                ),
                child: Motion.elevated(
                  borderRadius: BorderRadius.circular(35),
                  elevation: 10,
                  child: Card(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(35)),
                    child: Container(
                      padding: const EdgeInsets.only(
                          left: 28, right: 28, top: 20, bottom: 15),
                      child: Form(
                        key: _form,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          mainAxisSize: MainAxisSize.max,
                          children: [
                            if (_isLogin)
                              Text(
                                l10n.howGoodMemory,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            if (_isLogin) const SizedBox(height: 20),
                            if (!_isLogin)
                              UserImagePicker(
                                onPickImage: (image) => _selectedImage = image,
                              ),
                            if (!_isLogin)
                              TextFormField(
                                decoration: textInputDecoration(l10n.username),
                                enableSuggestions: false,
                                validator: (value) {
                                  if (value == null ||
                                      value.isEmpty ||
                                      value.trim().length < 4) {
                                    return l10n.minLetter(4);
                                  }
                                  return null;
                                },
                                onSaved: (value) => _enteredUserName = value!,
                              ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _emailController,
                              decoration: textInputDecoration(l10n.email),
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              textCapitalization: TextCapitalization.none,
                              validator: (value) {
                                if (value == null ||
                                    value.trim().isEmpty ||
                                    !value.contains('@')) {
                                  return l10n.validEmailPlease;
                                }
                                return null;
                              },
                              onSaved: (value) {
                                _enteredEmail = value!;
                              },
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              decoration: textInputDecoration(l10n.password),
                              obscureText: true,
                              validator: (value) {
                                if (value == null || value.trim().length < 6) {
                                  return l10n.minLetter(6);
                                }
                                return null;
                              },
                              onSaved: (value) {
                                _enteredPassword = value!;
                              },
                            ),
                            const SizedBox(
                              height: 12,
                            ),
                            if (_isLogin)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: !_isAuthenticating
                                      ? () => _resetPassword(l10n)
                                      : null,
                                  child: Text(l10n.forgotPassword),
                                ),
                              ),
                            ZeeButton(
                              text: _isLogin ? l10n.connection : l10n.register,
                              onPressed: _submit,
                              isLoading: _isAuthenticating,
                            ),
                            TextButton(
                              onPressed: !_isAuthenticating
                                  ? () {
                                      setState(() {
                                        _isLogin = !_isLogin;
                                      });
                                    }
                                  : null,
                              child: Text(_isLogin
                                  ? l10n.createAccount
                                  : l10n.alreadyHaveAccount),
                            ),
                            Row(children: [
                              Expanded(
                                  child: Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      child: const Divider())),
                              Text(l10n.or,
                                  style: TextStyle(color: Colors.grey[600])),
                              Expanded(
                                  child: Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      child: const Divider())),
                            ]),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: !_isAuthenticating
                                  ? () => _signInWithGoogle(l10n)
                                  : null,
                              icon: Icon(MdiIcons.google),
                              label: Text(l10n.signInGoogle),
                            ),
                            if (Platform.isIOS)
                              OutlinedButton.icon(
                                onPressed: !_isAuthenticating
                                    ? () => _signInWithApple(l10n)
                                    : null,
                                icon: Icon(MdiIcons.apple),
                                label: Text(l10n.signInApple),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Positioned(
          //   bottom: 40,
          //   left: 40,
          //   child: TextButton.icon(
          //       icon: const Icon(Icons.send),
          //       label: const Text('Test'),
          //       onPressed: () async {
          //         setState(() {
          //           _isAuthenticating = true;
          //         });
          //         await _firebase.signInWithEmailAndPassword(
          //           email: 'test@gmail.com',
          //           password: Env.passwordTest,
          //         );
          //         setState(() {
          //           _isAuthenticating = false;
          //         });
          //       }),
          // ),
          // Positioned(
          //   bottom: 40,
          //   right: 40,
          //   child: TextButton.icon(
          //       icon: const Icon(Icons.send),
          //       label: const Text('Malek'),
          //       onPressed: () async {
          //         setState(() {
          //           _isAuthenticating = true;
          //         });
          //         await _firebase.signInWithEmailAndPassword(
          //           email: 'malek@gmail.com',
          //           password: Env.passwordMalek,
          //         );
          //         setState(() {
          //           _isAuthenticating = false;
          //         });
          //       }),
          // ),
        ],
      ),
    );
  }
}
