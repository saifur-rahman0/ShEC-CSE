// lib/features/profile/presentation/screens/profile_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ShEC_CSE/features/dashboard/presentation/widgets/ambient_background.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:ShEC_CSE/core/services/storage_service.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:ShEC_CSE/features/auth/presentation/bloc/auth_event.dart';
import 'package:ShEC_CSE/features/auth/presentation/bloc/auth_state.dart';
import 'package:ShEC_CSE/core/services/image_processing_service.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:ShEC_CSE/core/utils/validation_rules.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import 'package:ShEC_CSE/backend/services/activity_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _emailController;
  late TextEditingController _universityIdController;
  late TextEditingController _classRollController;
  late TextEditingController _phoneController;
  late TextEditingController _duRegController;
  late TextEditingController _codeforcesController;
  late TextEditingController _vjudgeController;

  String? _selectedSession;
  String? _selectedBatch;

  String? _imageUrl;  
  File? _newImageFile; 
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    final profile = authState is AuthAuthenticated ? authState.profile : currentProfile.value;
    
    _firstNameController = TextEditingController(text: profile.firstName);
    _lastNameController = TextEditingController(text: profile.lastName);
    _emailController = TextEditingController(text: profile.email);
    _universityIdController = TextEditingController(text: profile.universityId);
    _classRollController = TextEditingController(text: profile.classRoll);
    _selectedSession = profile.session.isNotEmpty ? profile.session : null;
    _selectedBatch = profile.batch.isNotEmpty ? profile.batch : null;
    _phoneController = TextEditingController(text: profile.phone);
    _duRegController = TextEditingController(text: profile.duRegNo);
    _codeforcesController = TextEditingController(text: profile.codeforcesHandle);
    _vjudgeController = TextEditingController(text: profile.vjudgeHandle);
    _imageUrl = profile.imagePath;

    _checkLostData();
  }

  Future<void> _checkLostData() async {
    try {
      final ImagePicker picker = ImagePicker();
      final LostDataResponse response = await picker.retrieveLostData();
      if (response.isEmpty) return;
      if (response.file != null) {
        if (!mounted) return;
        
        final cropped = await ImageProcessingService.cropImage(
          context, 
          File(response.file!.path),
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        );
        
        if (cropped != null) {
          final processed = await ImageProcessingService.processAndConvert(cropped);
          if (processed != null) {
            setState(() => _newImageFile = processed);
          }
        }
      }
    } catch (e) {
      debugPrint('Error retrieving lost image data: $e');
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _universityIdController.dispose();
    _classRollController.dispose();
    _phoneController.dispose();
    _duRegController.dispose();
    _codeforcesController.dispose();
    _vjudgeController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        if (!mounted) return;
        
        final cropped = await ImageProcessingService.cropImage(
          context, 
          File(picked.path),
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1), 
        );
        
        if (cropped != null) {
          final processed = await ImageProcessingService.processAndConvert(cropped);
          if (processed != null) {
            setState(() => _newImageFile = processed);
          }
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<String?> _uploadProfilePic(File file) async {
    return StorageService.uploadFile(file, 'profile_pictures');
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      String? finalImageUrl = _imageUrl;

      if (_newImageFile != null) {
        finalImageUrl = await _uploadProfilePic(_newImageFile!);
        if (finalImageUrl == null) {
           throw Exception('Failed to upload image. Please try again.');
        }
      }

      final authState = context.read<AuthBloc>().state;
      final profile = authState is AuthAuthenticated ? authState.profile : currentProfile.value;
      final isSuperuser = profile.designation == 'President' || profile.designation == 'Vice President';

      final updatedProfile = profile.copyWith(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        name: '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        imagePath: finalImageUrl,
        universityId: isSuperuser ? _universityIdController.text.trim() : profile.universityId,
        classRoll: isSuperuser ? ValidationRules.formatClassRoll(_classRollController.text) : profile.classRoll,
        session: isSuperuser ? (_selectedSession ?? profile.session) : profile.session,
        batch: isSuperuser ? (_selectedBatch ?? profile.batch) : profile.batch,
        phone: isSuperuser ? _phoneController.text.trim() : profile.phone,
        duRegNo: isSuperuser ? _duRegController.text.trim() : profile.duRegNo,
        codeforcesHandle: _codeforcesController.text.trim(),
        vjudgeHandle: _vjudgeController.text.trim(),
      );

      context.read<AuthBloc>().add(
        AuthProfileUpdateRequested(profile: updatedProfile),
      );
    } catch (e) {
      setState(() => _isSubmitting = false);
      if (mounted) {
        SnackBarUtils.showError(context, e.toString());
      }
    }
  }

  ImageProvider? get _displayImage {
    if (_newImageFile != null) return FileImage(_newImageFile!);
    if (_imageUrl != null && _imageUrl!.isNotEmpty && _imageUrl!.startsWith('http')) {
      return NetworkImage(_imageUrl!);
    }
    return null;
  }

  void _showChangePasswordDialog() {
    final passwordCtrl = TextEditingController();
    final confirmPasswordCtrl = TextEditingController();
    bool showPassword = false;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            title: const Text('Change Password'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: !showPassword,
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Please enter a new password';
                      return ValidationRules.validatePassword(v, isSignup: true);
                    },
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(showPassword ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setModalState(() => showPassword = !showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: confirmPasswordCtrl,
                    obscureText: !showPassword,
                    validator: (v) {
                      if (v != passwordCtrl.text) return 'Passwords do not match';
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Confirm Password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await Supabase.instance.client.auth.updateUser(
                      UserAttributes(password: passwordCtrl.text.trim()),
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      SnackBarUtils.showSuccess(ctx, 'Password updated successfully!');
                    }
                  } catch (e) {
                    if (ctx.mounted) {
                      SnackBarUtils.showError(ctx, 'Failed to update password: $e');
                    }
                  }
                },
                child: const Text('Update'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCardSection({required String title, required IconData icon, required List<Widget> children}) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AmbientTimeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          title: const Text('My Profile'),
        ),
        body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (_isSubmitting) {
            if (state is AuthAuthenticated) {
              setState(() => _isSubmitting = false);
              SnackBarUtils.showSuccess(context, 'Profile updated successfully!');
            } else if (state is AuthError) {
              setState(() => _isSubmitting = false);
              SnackBarUtils.showError(context, state.message);
            }
          }
        },
        builder: (context, state) {
          final profile = state is AuthAuthenticated ? state.profile : currentProfile.value;
          final isSuperuser = profile.designation == 'President' || profile.designation == 'Vice President';
          final isLoading = state is AuthLoading || _isSubmitting;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 65,
                          backgroundColor: colors.primaryContainer,
                          backgroundImage: _displayImage,
                          child: _displayImage == null
                              ? Text(
                                  (profile.firstName.isNotEmpty
                                      ? profile.firstName[0]
                                      : '?').toUpperCase(),
                                  style: TextStyle(fontSize: 52, fontWeight: FontWeight.bold, color: colors.onPrimaryContainer),
                                )
                              : null,
                        ),
                        Tooltip(
                          message: 'Upload Profile Picture',
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: colors.primary,
                              child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (profile.role == UserRole.committeeMember || profile.role == UserRole.superUser) ...[
                    FutureBuilder<int>(
                      future: ActivityService.fetchUserContributionScore(profile.id),
                      builder: (context, snapshot) {
                        final score = snapshot.data ?? 0;
                        return Card(
                          color: colors.primaryContainer.withOpacity(0.15),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: colors.primary.withOpacity(0.2)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              children: [
                                const Icon(Icons.star_rounded, color: Colors.amber, size: 28),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Contribution Score',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: colors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Based on your actions in the app',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: colors.onSurface.withOpacity(0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '$score',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: colors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildCardSection(
                    title: 'Personal Information',
                    icon: Icons.person_outline,
                    children: [
                      _buildTextField('First Name', _firstNameController, Icons.person),
                      const SizedBox(height: 16),
                      _buildTextField('Last Name', _lastNameController, Icons.person_outline),
                      const SizedBox(height: 16),
                      _buildTextField('Email (Read Only)', _emailController, Icons.email, readOnly: true),
                      const SizedBox(height: 16),
                      _buildTextField('Phone', _phoneController, Icons.phone, readOnly: !isSuperuser),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildCardSection(
                    title: isSuperuser ? 'Academic Information' : 'Academic Information (Locked)',
                    icon: Icons.school_outlined,
                    children: [
                      _buildTextField('University ID', _universityIdController, Icons.badge, readOnly: !isSuperuser),
                      const SizedBox(height: 16),
                      _buildTextField('Class Roll', _classRollController, Icons.numbers, readOnly: !isSuperuser),
                      const SizedBox(height: 16),
                      
                      if (isSuperuser) ...[
                        Builder(builder: (context) {
                          final generatedSessions = [for (var i = 2015; i <= 2026; i++) '${i}-${i + 1}'];
                          if (_selectedSession != null && _selectedSession!.isNotEmpty && !generatedSessions.contains(_selectedSession)) {
                            generatedSessions.add(_selectedSession!);
                            generatedSessions.sort((a, b) => b.compareTo(a));
                          }
                          return DropdownButtonFormField<String>(
                            value: _selectedSession,
                            decoration: _inputDecoration('Session', Icons.date_range),
                            validator: (v) => ValidationRules.validateRequired(v, 'Session'),
                            items: generatedSessions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                            onChanged: (val) => setState(() => _selectedSession = val),
                          );
                        }),
                        const SizedBox(height: 16),
                        Builder(builder: (context) {
                          final generatedBatches = [for (var i = 1; i <= 10; i++) '$i'];
                          if (_selectedBatch != null && _selectedBatch!.isNotEmpty && !generatedBatches.contains(_selectedBatch)) {
                            generatedBatches.add(_selectedBatch!);
                          }
                          generatedBatches.sort((a, b) => int.parse(a).compareTo(int.parse(b)));
                          return DropdownButtonFormField<String>(
                            value: _selectedBatch,
                            decoration: _inputDecoration('Batch', Icons.group),
                            validator: (v) => ValidationRules.validateRequired(v, 'Batch'),
                            items: generatedBatches.map((s) => DropdownMenuItem(value: s, child: Text('Batch $s'))).toList(),
                            onChanged: (val) => setState(() => _selectedBatch = val),
                          );
                        }),
                      ]
                      else ...[
                        _buildTextField('Session', TextEditingController(text: _selectedSession), Icons.date_range, readOnly: true),
                        const SizedBox(height: 16),
                        _buildTextField('Batch', TextEditingController(text: _selectedBatch != null ? 'Batch $_selectedBatch' : ''), Icons.group, readOnly: true),
                      ],
                      
                      const SizedBox(height: 16),
                      _buildTextField('DU Registration No.', _duRegController, Icons.app_registration, readOnly: !isSuperuser),
                      
                      if (!isSuperuser)
                        const Padding(
                           padding: EdgeInsets.only(top: 12.0),
                           child: Text(
                            'Contact admin to update academic details.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic),
                          ),
                        ),
                    ]
                  ),
                  const SizedBox(height: 16),
                  
                  _buildCardSection(
                    title: 'Competitive Programming Handles',
                    icon: Icons.code_rounded,
                    children: [
                      TextFormField(
                        controller: _codeforcesController,
                        decoration: _inputDecoration('Codeforces Handle (Optional)', Icons.leaderboard_outlined),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _vjudgeController,
                        decoration: _inputDecoration('VJudge Handle (Optional)', Icons.terminal_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildCardSection(
                    title: 'Security',
                    icon: Icons.security,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _showChangePasswordDialog,
                        icon: const Icon(Icons.lock_reset),
                        label: const Text('Change Password'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: colors.primary),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 32),

                  ElevatedButton(
                    onPressed: isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                    ),
                    child: isLoading
                        ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Save Changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

  InputDecoration _inputDecoration(String label, IconData icon, {bool readOnly = false}) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        icon, 
        color: readOnly ? colors.onSurface.withOpacity(0.4) : colors.primary,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: readOnly,
      fillColor: readOnly ? colors.onSurface.withOpacity(0.05) : null,
      isDense: true,
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, IconData icon, {bool readOnly = false, TextInputType? keyboardType}) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      decoration: _inputDecoration(label, icon, readOnly: readOnly),
      validator: (v) {
        if (readOnly) return null;
        
        final cleanLabel = label.toLowerCase();
        if (cleanLabel.contains('first name')) {
          return ValidationRules.validateRequired(v, 'First Name');
        } else if (cleanLabel.contains('last name')) {
          return ValidationRules.validateRequired(v, 'Last Name');
        } else if (cleanLabel.contains('email')) {
          return ValidationRules.validateEmail(v);
        } else if (cleanLabel.contains('phone')) {
          return ValidationRules.validatePhone(v);
        } else if (cleanLabel.contains('university id')) {
          return ValidationRules.validateUniversityId(v);
        } else if (cleanLabel.contains('class roll')) {
          return ValidationRules.validateClassRoll(v);
        } else if (cleanLabel.contains('registration')) {
          return ValidationRules.validateDuReg(v);
        }
        
        return v == null || v.isEmpty ? '$label is required' : null;
      },
    );
  }
}
