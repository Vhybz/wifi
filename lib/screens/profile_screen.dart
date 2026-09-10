import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/providers.dart';
import '../core/error_utils.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _usernameController;
  late TextEditingController _phoneController;
  late TextEditingController _dobController;
  late TextEditingController _emailController;

  bool _isLoading = false;
  bool _isEditMode = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    final user = ref.read(supabaseServiceProvider).currentUser;
    final metadata = user?.userMetadata ?? {};
    
    final firstName = metadata['first_name'] ?? '';
    final surname = metadata['surname'] ?? '';
    final displayName = firstName.isNotEmpty ? '$firstName $surname' : (metadata['username'] ?? '');

    _usernameController = TextEditingController(text: displayName);
    _phoneController = TextEditingController(text: metadata['phone'] ?? '');
    _dobController = TextEditingController(text: metadata['dob'] ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _avatarUrl = metadata['avatar_url'];
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
      maxWidth: 400,
    );

    if (image != null) {
      setState(() => _isLoading = true);
      try {
        final bytes = await image.readAsBytes();
        final fileName = image.name;
        final url = await ref.read(supabaseServiceProvider).uploadAvatar(bytes, fileName);
        if (url != null) {
          setState(() => _avatarUrl = url);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Profile photo updated!')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ErrorUtils.getFriendlyAuthErrorMessage(e)),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _selectDate(BuildContext context, Color primaryColor) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dobController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _handleUpdate() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    
    final names = _usernameController.text.trim().split(' ');
    final firstName = names.isNotEmpty ? names[0] : '';
    final surname = names.length > 1 ? names.sublist(1).join(' ') : '';

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          data: {
            'username': _usernameController.text,
            'first_name': firstName,
            'surname': surname,
            'phone': _phoneController.text,
            'dob': _dobController.text,
            if (_avatarUrl != null) 'avatar_url': _avatarUrl,
          },
        ),
      );

      if (mounted) {
        setState(() => _isEditMode = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Only pop if we are in a pushed route (e.g. from Settings)
        if (Navigator.of(context).canPop()) {
          Navigator.pop(context);
        } else {
          // If we are in the main HomeScreen tab, return to Dashboard
          ref.read(navHistoryProvider.notifier).push(0);
          ref.read(navigationProvider.notifier).state = 0;
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorUtils.getFriendlyAuthErrorMessage(e)),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeData = ref.watch(themeProvider);
    final primaryColor = themeData.primaryColor;
    final theme = Theme.of(context);
    final scansAsync = ref.watch(scansStreamProvider);
    final devicesAsync = ref.watch(devicesStreamProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          // Stylish Header
          SliverAppBar(
            expandedHeight: 200.0,
            floating: false,
            pinned: true,
            backgroundColor: primaryColor,
            elevation: 0,
            actions: [
              if (!_isEditMode)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: IconButton(
                    icon: const Icon(Icons.edit_rounded, color: Colors.white),
                    onPressed: () => setState(() => _isEditMode = true),
                    tooltip: 'Edit Profile',
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => setState(() => _isEditMode = false),
                    tooltip: 'Cancel',
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      primaryColor,
                      primaryColor.withValues(alpha: 0.8),
                    ],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 5)),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 55,
                            backgroundColor: Colors.white,
                            backgroundImage: (_avatarUrl != null && _avatarUrl!.isNotEmpty) 
                                ? NetworkImage(_avatarUrl!) 
                                : null,
                            child: (_avatarUrl == null || _avatarUrl!.isEmpty) 
                                ? Icon(Icons.person_rounded, color: primaryColor, size: 60)
                                : null,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _isLoading ? null : _pickImage,
                            child: CircleAvatar(
                              backgroundColor: Colors.white,
                              radius: 18,
                              child: _isLoading 
                                  ? SizedBox(
                                      width: 15, 
                                      height: 15, 
                                      child: CircularProgressIndicator(color: primaryColor, strokeWidth: 2)
                                    )
                                  : Icon(Icons.camera_alt_rounded, color: primaryColor, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(25, 30, 25, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Account Stats Card
                    Row(
                      children: [
                        _buildStatBox(
                          context, 
                          'Scans', 
                          scansAsync.when(data: (s) => s.length.toString(), loading: () => '...', error: (err, stack) => '0'),
                          Icons.radar_rounded
                        ),
                        const SizedBox(width: 15),
                        _buildStatBox(
                          context, 
                          'Devices', 
                          devicesAsync.when(data: (d) => d.length.toString(), loading: () => '...', error: (err, stack) => '0'),
                          Icons.devices_other_rounded
                        ),
                      ],
                    ),
                    const SizedBox(height: 35),
                    
                    _buildSectionHeader(context, 'PERSONAL INFORMATION'),
                    const SizedBox(height: 15),
                    
                    _buildInputField(
                      label: 'Full Name',
                      controller: _usernameController,
                      icon: Icons.person_outline_rounded,
                      readOnly: !_isEditMode,
                      validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 15),
                    _buildInputField(
                      label: 'Phone Number',
                      controller: _phoneController,
                      icon: Icons.phone_android_rounded,
                      keyboardType: TextInputType.phone,
                      readOnly: !_isEditMode,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 15),
                    _buildInputField(
                      label: 'Date of Birth',
                      controller: _dobController,
                      icon: Icons.cake_outlined,
                      readOnly: true,
                      onTap: _isEditMode ? () => _selectDate(context, primaryColor) : null,
                    ),
                    
                    const SizedBox(height: 35),
                    _buildSectionHeader(context, 'SECURITY'),
                    const SizedBox(height: 15),
                    
                    _buildInputField(
                      label: 'Email Address',
                      controller: _emailController,
                      icon: Icons.alternate_email_rounded,
                      readOnly: true,
                      enabled: false,
                    ),
                    
                    const SizedBox(height: 45),
                    
                    if (_isEditMode) ...[
                      if (_isLoading)
                        const Center(child: CircularProgressIndicator())
                      else
                        SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: ElevatedButton(
                            onPressed: _handleUpdate,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              elevation: 8,
                              shadowColor: primaryColor.withValues(alpha: 0.4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: const Text(
                              'SAVE CHANGES', 
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2)
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(BuildContext context, String label, String value, IconData icon) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(25),
          boxShadow: const [
            BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5)),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.primary.withValues(alpha: 0.6), size: 24),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: theme.disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w900,
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool readOnly = false,
    bool enabled = true,
    VoidCallback? onTap,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: enabled ? Colors.transparent : Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(15),
      ),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        enabled: enabled,
        onTap: onTap,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        style: const TextStyle(fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 22),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Colors.blueAccent, width: 2),
          ),
          labelStyle: const TextStyle(fontWeight: FontWeight.normal),
        ),
      ),
    );
  }
}
