import 'package:fit_tracker_app/api_service/apiservice.dart';
import 'package:fit_tracker_app/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'setgoal.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();

  TimeOfDay _waterTime = const TimeOfDay(hour: 08, minute: 00);
  TimeOfDay _workoutTime = const TimeOfDay(hour: 17, minute: 00);

  String? _selectedGoal;
  bool _isUploading = false;
  bool _workoutReminders = true;
  bool _waterIntake = false;

  final List<String> _goals = [
    "Lose Weight",
    "Gain Muscle",
    "Stay Fit",
    "Endurance",
  ];
  Future<Map<String, dynamic>?>? _profileFuture;

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
    _loadProfile();
  }

  Future<void> _initializeNotifications() async {
    await NotificationService.init();

    await NotificationService.notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _workoutReminders = prefs.getBool('workout_notif') ?? true;
      _waterIntake = prefs.getBool('water_notif') ?? false;
    });
  }

  void _loadProfile() {
    setState(() {
      _profileFuture = ApiService().fetchUserProfile();
    });
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );

    if (pickedFile != null) {
      setState(() => _isUploading = true);
      try {
        final newImageName = await ApiService().uploadProfileImage(pickedFile);
        if (newImageName != null) {
          _showSnackBar("Image updated successfully!", isError: false);
          _loadProfile();
        }
      } catch (e) {
        _showSnackBar("Error: $e");
      } finally {
        if (mounted) setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _updateFullProfile() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? userId = prefs.getString('user_id');

    if (userId == null) {
      _showSnackBar("Session expired. Please log in.");
      return;
    }

    final result = await ApiService().updateProfileText(
      userId: userId,
      name: _nameController.text,
      age: _ageController.text,
      weight: _weightController.text,
      height: _heightController.text,
      goal: _selectedGoal ?? _goals[0],
    );

    if (result) {
      _loadProfile();
      if (mounted) Navigator.pop(context);
      _showSnackBar("Profile Updated!", isError: false);
    }
  }

  void _showHelpSupportSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Help & Support",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            ListTile(
              leading: const Icon(Icons.email_outlined, color: Colors.blue),
              title: const Text("Email Support"),
              subtitle: const Text("support@fittracker.com"),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(
                Icons.question_answer_outlined,
                color: Colors.green,
              ),
              title: const Text("FAQs"),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  void _onNotificationToggle(bool value, String type) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (type == 'workout') {
        _workoutReminders = value;
        prefs.setBool('workout_notif', value);
        value
            ? _scheduleNotification('workout')
            : NotificationService.cancelNotification(102);
      } else {
        _waterIntake = value;
        prefs.setBool('water_notif', value);
        value
            ? _scheduleNotification('water')
            : NotificationService.cancelNotification(101);
      }
    });
  }

  void _scheduleNotification(String type) {
    if (type == 'water') {
      NotificationService.showScheduledNotification(
        id: 101,
        title: "Drink Water! 💧",
        body: "It's time to hydrate.",
        hour: _waterTime.hour,
        minute: _waterTime.minute,
      );
    } else {
      NotificationService.showScheduledNotification(
        id: 102,
        title: "Workout Time! 🏋️",
        body: "Time to hit your daily goal!",
        hour: _workoutTime.hour,
        minute: _workoutTime.minute,
      );
    }
  }

  Future<void> _selectTime(BuildContext context, String type) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: type == 'water' ? _waterTime : _workoutTime,
    );
    if (picked != null) {
      setState(() {
        if (type == 'water') {
          _waterTime = picked;
          if (_waterIntake) _scheduleNotification('water');
        } else {
          _workoutTime = picked;
          if (_workoutReminders) _scheduleNotification('workout');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFE52E71)),
            );
          }
          if (snapshot.hasError || snapshot.data == null)
            return _buildErrorState();

          final userData = snapshot.data!;
          return SingleChildScrollView(
            child: Column(
              children: [
                _buildDynamicHeader(
                  userData['fullName'] ?? 'User',
                  userData['profileImage'],
                ),
                _buildSectionTitle('NOTIFICATIONS'),
                _buildSettingsCard([
                  _buildSwitchTile(
                    'Workout (${_workoutTime.format(context)})',
                    Icons.notifications_none,
                    Colors.orange,
                    _workoutReminders,
                    (v) => _onNotificationToggle(v, 'workout'),
                    onTap: () => _selectTime(context, 'workout'),
                  ),
                  _buildSwitchTile(
                    'Water (${_waterTime.format(context)})',
                    Icons.opacity,
                    Colors.blue,
                    _waterIntake,
                    (v) => _onNotificationToggle(v, 'water'),
                    onTap: () => _selectTime(context, 'water'),
                  ),
                ]),
                _buildSectionTitle('ACCOUNT'),
                _buildSettingsCard([
                  _buildNavigationTile(
                    'Edit Profile',
                    Icons.person_outline,
                    Colors.grey,
                    onTap: () => _showEditSheet(userData),
                  ),
                  _buildNavigationTile(
                    'Help & Support',
                    Icons.help_outline,
                    Colors.grey,
                    onTap: _showHelpSupportSheet,
                  ),
                ]),
                const SizedBox(height: 30),
                _buildLogoutButton(),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDynamicHeader(String name, String? profileImage) {
    final String imageUrl = profileImage != null
        ? "${ApiService.baseUrl}/uploads/$profileImage"
        : "";
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 60, 20, 40),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF8C3B), Color(0xFFE52E71)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Welcome back,",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 16,
                  ),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _isUploading ? null : _pickAndUploadImage,
            child: CircleAvatar(
              radius: 40,
              backgroundColor: Colors.white24,
              child: _isUploading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : ClipOval(
                      child: profileImage != null && profileImage.isNotEmpty
                          ? Image.network(
                              imageUrl,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 40,
                              ),
                            )
                          : const Icon(
                              Icons.person,
                              color: Colors.white,
                              size: 40,
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(25, 25, 25, 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    ),
  );

  Widget _buildSettingsCard(List<Widget> children) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
    ),
    child: Column(children: children),
  );

  Widget _buildSwitchTile(
    String t,
    IconData i,
    Color c,
    bool v,
    Function(bool) onChanged, {
    VoidCallback? onTap,
  }) => ListTile(
    onTap: onTap,
    leading: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(i, color: c, size: 20),
    ),
    title: Text(t),
    trailing: Switch.adaptive(
      value: v,
      activeColor: const Color(0xFFE52E71),
      onChanged: onChanged,
    ),
  );

  Widget _buildNavigationTile(
    String t,
    IconData i,
    Color c, {
    required VoidCallback onTap,
  }) => ListTile(
    leading: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(i, color: c, size: 20),
    ),
    title: Text(t),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );

  void _showSnackBar(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showEditSheet(Map<String, dynamic> data) {
    _nameController.text = data['fullName'] ?? '';
    _ageController.text = (data['age'] ?? '').toString();
    _weightController.text = (data['weight'] ?? '').toString();
    _heightController.text = (data['height'] ?? '').toString();
    _selectedGoal = _goals.contains(data['fitnessGoal'])
        ? data['fitnessGoal']
        : _goals[0];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Edit Profile",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              _buildPopupTextField(
                _nameController,
                "Full Name",
                TextInputType.text,
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: _buildPopupTextField(
                      _ageController,
                      "Age",
                      TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildPopupTextField(
                      _weightController,
                      "Weight (kg)",
                      TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              _buildPopupTextField(
                _heightController,
                "Height (cm)",
                TextInputType.number,
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                value: _selectedGoal,
                items: _goals
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (val) => setSheetState(() => _selectedGoal = val),
                decoration: const InputDecoration(
                  labelText: "Fitness Goal",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 25),
              ElevatedButton(
                onPressed: _updateFullProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE52E71),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "Save Changes",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopupTextField(
    TextEditingController controller,
    String label,
    TextInputType type,
  ) => TextField(
    controller: controller,
    keyboardType: type,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );

  Widget _buildLogoutButton() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: ElevatedButton.icon(
      icon: const Icon(Icons.logout),
      label: const Text('Log Out'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red.shade50,
        foregroundColor: Colors.red,
        minimumSize: const Size(double.infinity, 55),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      onPressed: () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        if (mounted)
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const Setgoal()),
            (route) => false,
          );
      },
    ),
  );

  Widget _buildErrorState() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.wifi_off, size: 50),
        const Text("Unable to load profile"),
        TextButton(onPressed: _loadProfile, child: const Text("Retry")),
      ],
    ),
  );
}
