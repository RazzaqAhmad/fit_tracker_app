import 'package:flutter/material.dart';
import 'package:fit_tracker_app/api_service/apiservice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LogWorkoutScreen extends StatefulWidget {
  const LogWorkoutScreen({super.key});

  @override
  State<LogWorkoutScreen> createState() => _LogWorkoutScreenState();
}

class _LogWorkoutScreenState extends State<LogWorkoutScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _setsController = TextEditingController();
  final TextEditingController _repsController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();

  final ApiService _apiService = ApiService();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _saveWorkout() async {
    final String exerciseName = _nameController.text.trim();

    if (exerciseName.isEmpty) {
      _showSnackBar('Please enter an exercise name');
      return;
    }

    if (_setsController.text.isEmpty || _repsController.text.isEmpty) {
      _showSnackBar('Please enter sets and reps');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? userId = prefs.getString('user_id');

      if (userId == null || userId == "null" || userId.isEmpty) {
        _showSnackBar('User ID not found. Please set your profile first.');
        setState(() => _isLoading = false);
        return;
      }

      final bool success = await _apiService.sendWorkout(
        userId: userId,
        exercise: exerciseName,
        sets: int.tryParse(_setsController.text) ?? 0,
        reps: int.tryParse(_repsController.text) ?? 0,
        weight: int.tryParse(_weightController.text) ?? 0,
        duration: int.tryParse(_durationController.text) ?? 0,
      );

      if (mounted) {
        if (success) {
          _showSnackBar('Workout Saved Successfully!', isError: false);

          _clearFields();
          Navigator.pop(context);
        } else {
          _showSnackBar('Server rejected workout data (Error 400).');
        }
      }
    } catch (e) {
      if (mounted) _showSnackBar('Connection Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _clearFields() {
    _nameController.clear();
    _setsController.clear();
    _repsController.clear();
    _weightController.clear();
    _durationController.clear();
  }

  void _showSnackBar(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel("Exercise Name"),
                  _buildTextField(
                    "e.g., Bench Press",
                    _nameController,
                    TextInputType.text,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _buildInputGroup("Sets", "3", _setsController),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInputGroup("Reps", "12", _repsController),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInputGroup(
                          "Weight (kg)",
                          "60",
                          _weightController,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildLabel("Duration (minutes)"),
                  _buildTextField(
                    "45",
                    _durationController,
                    TextInputType.number,
                  ),
                  const SizedBox(height: 30),
                  _buildSubmitButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.only(top: 50, bottom: 20),
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF8C3B), Color(0xFFE52E71)],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: Text(
              'Log Workout',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF8C3B), Color(0xFFE52E71)],
          ),
        ),
        child: ElevatedButton(
          onPressed: _isLoading ? null : _saveWorkout,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text(
                  'Save Workout',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  Widget _buildTextField(
    String hint,
    TextEditingController controller,
    TextInputType type,
  ) {
    return TextField(
      controller: controller,
      keyboardType: type,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildInputGroup(
    String label,
    String hint,
    TextEditingController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        _buildTextField(hint, controller, TextInputType.number),
      ],
    );
  }
}
