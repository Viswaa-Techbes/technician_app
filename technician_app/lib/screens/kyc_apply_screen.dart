import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../core/network/api_config.dart';

class KycApplyScreen extends StatefulWidget {
  const KycApplyScreen({super.key});

  @override
  State<KycApplyScreen> createState() => _KycApplyScreenState();
}

class _KycApplyScreenState extends State<KycApplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _specialtyCtrl = TextEditingController();
  final _skillsCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();
  final _panCtrl = TextEditingController();

  String _role = 'technician';
  bool _submitting = false;
  bool _submitted = false;

  final Map<String, Map<String, dynamic>> _uploadedDocs = {};
  final Map<String, bool> _uploadingField = {};

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _specialtyCtrl.dispose();
    _skillsCtrl.dispose();
    _addressCtrl.dispose();
    _pincodeCtrl.dispose();
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();
    super.dispose();
  }

  MediaType _guessContentType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    if (lower.endsWith('.pdf')) return MediaType('application', 'pdf');
    return MediaType('image', 'jpeg');
  }

  Future<void> _pickAndUpload({
    required String fieldKey,
    required String label,
    bool allowPdf = true,
    bool frontCameraOnly = false,
  }) async {
    String? sourceChoice;
    if (frontCameraOnly) {
      sourceChoice = 'camera_front';
    } else {
      sourceChoice = await showModalBottomSheet<String>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF1E3A8A)),
                title: const Text('Take Photo (Camera)'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF1E3A8A)),
                title: const Text('Choose Image from Gallery'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (allowPdf)
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFDC2626)),
                  title: const Text('Choose PDF / File'),
                  onTap: () => Navigator.pop(ctx, 'pdf'),
                ),
            ],
          ),
        ),
      );
    }

    if (sourceChoice == null) return;

    List<int>? bytes;
    String? filename;

    if (sourceChoice == 'camera' || sourceChoice == 'camera_front') {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice:
            sourceChoice == 'camera_front' ? CameraDevice.front : CameraDevice.rear,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (photo == null) return;
      bytes = await photo.readAsBytes();
      filename = photo.name;
    } else if (sourceChoice == 'gallery') {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (photo == null) return;
      bytes = await photo.readAsBytes();
      filename = photo.name;
    } else {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      bytes = result.files.first.bytes;
      filename = result.files.first.name;
    }

    if (bytes == null || filename == null) return;

    setState(() => _uploadingField[fieldKey] = true);
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/v2/upload/kyc');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: _guessContentType(filename),
        ),
      );

      final streamed = await request.send();
      final bodyStr = await streamed.stream.bytesToString();
      final json = jsonDecode(bodyStr) as Map<String, dynamic>;

      if (streamed.statusCode >= 200 && streamed.statusCode < 300 && json['success'] == true) {
        setState(() {
          _uploadedDocs[fieldKey] = {
            'url': json['url'] ?? json['fileUrl'],
            'publicId': json['publicId'] ?? '',
            'type': json['type'] ?? 'image',
            'filename': filename,
          };
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$label uploaded!'), backgroundColor: Colors.green.shade700),
          );
        }
      } else {
        throw Exception(json['message'] ?? 'Upload failed (${streamed.statusCode})');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload $label: $e'), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingField[fieldKey] = false);
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) return;

    if (_uploadedDocs['aadhaarFront'] == null ||
        _uploadedDocs['aadhaarBack'] == null ||
        _uploadedDocs['selfie'] == null ||
        _uploadedDocs['signature'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload Aadhaar Front, Aadhaar Back, Profile Selfie, and Digital Signature.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/v2/kyc/apply'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fullName': _nameCtrl.text.trim(),
          'mobileNumber': _mobileCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'role': _role,
          'specialty': _specialtyCtrl.text.trim(),
          'skills': _skillsCtrl.text.trim(),
          'address': _addressCtrl.text.trim(),
          'pincode': _pincodeCtrl.text.trim(),
          'aadhaarNumber': _aadhaarCtrl.text.trim(),
          'panNumber': _panCtrl.text.trim(),
          'kycDocuments': {
            'aadhaarFront': _uploadedDocs['aadhaarFront'],
            'aadhaarBack': _uploadedDocs['aadhaarBack'],
            'selfie': _uploadedDocs['selfie'],
            'signature': _uploadedDocs['signature'],
            if (_uploadedDocs['panCard'] != null) 'panCard': _uploadedDocs['panCard'],
          },
        }),
      );

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300 && json['success'] == true) {
        setState(() => _submitted = true);
      } else {
        throw Exception(json['message'] ?? 'Submission failed (${res.statusCode})');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildUploadTile({
    required String fieldKey,
    required String label,
    required IconData icon,
    bool requiredField = true,
    bool allowPdf = true,
    bool frontCameraOnly = false,
  }) {
    final uploaded = _uploadedDocs[fieldKey];
    final isBusy = _uploadingField[fieldKey] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: uploaded != null ? const Color(0xFFF0FDF4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: uploaded != null ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            uploaded != null ? Icons.check_circle_rounded : icon,
            color: uploaded != null ? const Color(0xFF16A34A) : const Color(0xFF1E3A8A),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$label${requiredField ? ' *' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF0F172A)),
                ),
                Text(
                  uploaded != null ? (uploaded['filename']?.toString() ?? 'Uploaded') : 'Tap Upload to attach',
                  style: TextStyle(fontSize: 11.5, color: uploaded != null ? const Color(0xFF15803D) : Colors.grey.shade600),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: isBusy
                ? null
                : () => _pickAndUpload(
                      fieldKey: fieldKey,
                      label: label,
                      allowPdf: allowPdf,
                      frontCameraOnly: frontCameraOnly,
                    ),
            style: ElevatedButton.styleFrom(
              backgroundColor: uploaded != null ? const Color(0xFF16A34A) : const Color(0xFF1E3A8A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: isBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(uploaded != null ? 'Replace' : 'Upload', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildField(
    TextEditingController ctrl,
    String label,
    String hint, {
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: ctrl,
        keyboardType: keyboardType,
        validator: requiredField
            ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null
            : null,
        decoration: InputDecoration(
          labelText: '$label${requiredField ? ' *' : ''}',
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                    child: const Icon(Icons.verified_rounded, size: 48, color: Color(0xFF16A34A)),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'KYC Application Submitted!',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Your details and proofs have been sent to TechBes Admin. Once approved, Admin will create your employee account and share your Login ID & Password.',
                    style: TextStyle(fontSize: 14.5, height: 1.5, color: Color(0xFF475569)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Back to Login', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Apply for KYC', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Personal & Role Details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            _buildField(_nameCtrl, 'Full Name', 'Enter your full name'),
            _buildField(_mobileCtrl, 'Mobile Number', '10-digit mobile number', keyboardType: TextInputType.phone),
            _buildField(_emailCtrl, 'Email Address', 'name@example.com', keyboardType: TextInputType.emailAddress, requiredField: false),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: 'Applying Role *',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: const [
                  DropdownMenuItem(value: 'technician', child: Text('Technician')),
                  DropdownMenuItem(value: 'manager', child: Text('Manager')),
                ],
                onChanged: (v) => setState(() => _role = v ?? 'technician'),
              ),
            ),
            _buildField(_specialtyCtrl, 'Specialty / Category', 'e.g. CCTV Installation, Networking', requiredField: false),
            _buildField(_skillsCtrl, 'Skills (Comma Separated)', 'e.g. DVR Setup, IP Camera, Cabling', requiredField: false),
            _buildField(_addressCtrl, 'Full Address', 'Street, Area, City'),
            _buildField(_pincodeCtrl, 'Pincode', '6-digit pincode', keyboardType: TextInputType.number),
            const SizedBox(height: 10),
            const Text(
              'Identity & Verification Proofs',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            _buildField(_aadhaarCtrl, 'Aadhaar Number', '12-digit Aadhaar number', keyboardType: TextInputType.number),
            _buildField(_panCtrl, 'PAN Number (Optional)', 'ABCDE1234F', requiredField: false),
            _buildUploadTile(fieldKey: 'aadhaarFront', label: 'Aadhaar Front Image/PDF', icon: Icons.credit_card_rounded),
            _buildUploadTile(fieldKey: 'aadhaarBack', label: 'Aadhaar Back Image/PDF', icon: Icons.credit_card_outlined),
            _buildUploadTile(
              fieldKey: 'selfie',
              label: 'Profile Selfie Photo',
              icon: Icons.face_retouching_natural_rounded,
              allowPdf: false,
              frontCameraOnly: true,
            ),
            _buildUploadTile(fieldKey: 'signature', label: 'Digital Signature', icon: Icons.draw_rounded),
            _buildUploadTile(
              fieldKey: 'panCard',
              label: 'PAN / Skill Certificate (Optional)',
              icon: Icons.badge_outlined,
              requiredField: false,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submitApplication,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _submitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('SUBMIT KYC APPLICATION', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
