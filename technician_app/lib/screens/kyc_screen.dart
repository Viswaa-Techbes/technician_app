import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';

import '../services/api_service.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import 'approval_required_screen.dart';

class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  bool _isLoading = false;
  Map<String, dynamic>? _kycData;
  String _kycStatus = 'Pending';
  String _rejectionReason = '';

  // Form Controllers
  final _aadhaarController = TextEditingController();
  final _panController = TextEditingController();
  final _accNameController = TextEditingController();
  final _accNoController = TextEditingController();
  final _ifscController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _skillsController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _addressController = TextEditingController();
  final _pincodeController = TextEditingController();

  // Document objects and URLs
  String? _aadhaarFrontUrl;
  String? _aadhaarBackUrl;
  String? _panUrl;
  String? _signatureUrl;
  String? _bankProofUrl;
  String? _selfieUrl;

  Map<String, dynamic>? _aadhaarFrontDoc;
  Map<String, dynamic>? _aadhaarBackDoc;
  Map<String, dynamic>? _panDoc;
  Map<String, dynamic>? _signatureDoc;
  Map<String, dynamic>? _bankProofDoc;
  Map<String, dynamic>? _selfieDoc;

  String _uploadProgressText = "";
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchKycStatus();
  }

  Future<void> _fetchKycStatus() async {
    setState(() => _isLoading = true);
    try {
      final session = ref.read(authProvider);
      if (session == null) throw Exception("Not logged in");

      final api = ref.read(apiServiceProvider);
      
      final url = Uri.parse('${api.baseUrl}/api/v2/kyc/me');
      final response = await http.get(url, headers: {
        'Authorization': 'Bearer ${session.token}',
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body)['data'];
        setState(() {
          _kycStatus = data['kycStatus'] ?? 'Pending';
          _rejectionReason = data['kycRejectionReason'] ?? '';
          _kycData = data['kycDetails'] ?? {};
          
          final kycDocs = data['kycDocuments'] ?? {};
          _aadhaarFrontDoc = kycDocs['aadhaarFront'];
          _aadhaarBackDoc = kycDocs['aadhaarBack'];
          _panDoc = kycDocs['panCard'];
          _signatureDoc = kycDocs['signature'];
          _bankProofDoc = kycDocs['bankProof'];
          _selfieDoc = kycDocs['selfie'];

          if (_kycData != null) {
            _aadhaarController.text = _kycData!['aadhaarNumber'] ?? '';
            _panController.text = _kycData!['panNumber'] ?? '';
            
            _aadhaarFrontUrl = _aadhaarFrontDoc?['url'] ?? _kycData!['aadhaarImageFront'];
            _aadhaarBackUrl = _aadhaarBackDoc?['url'] ?? _kycData!['aadhaarImageBack'];
            _panUrl = _panDoc?['url'] ?? _kycData!['panImage'];
            _signatureUrl = _signatureDoc?['url'] ?? _kycData!['signatureImage'];
            _bankProofUrl = _bankProofDoc?['url'];
            _selfieUrl = _selfieDoc?['url'];

            // Initialize Doc maps from legacy URLs if they are not yet set
            _aadhaarFrontDoc ??= _aadhaarFrontUrl != null ? {'url': _aadhaarFrontUrl, 'type': 'image'} : null;
            _aadhaarBackDoc ??= _aadhaarBackUrl != null ? {'url': _aadhaarBackUrl, 'type': 'image'} : null;
            _panDoc ??= _panUrl != null ? {'url': _panUrl, 'type': 'image'} : null;
            _signatureDoc ??= _signatureUrl != null ? {'url': _signatureUrl, 'type': 'image'} : null;
            _bankProofDoc ??= _bankProofUrl != null ? {'url': _bankProofUrl, 'type': 'image'} : null;
            _selfieDoc ??= _selfieUrl != null ? {'url': _selfieUrl, 'type': 'image'} : null;
            
            final bank = _kycData!['bankDetails'] ?? {};
            _accNameController.text = bank['accountName'] ?? '';
            _accNoController.text = bank['accountNumber'] ?? '';
            _ifscController.text = bank['ifscCode'] ?? '';
            _bankNameController.text = bank['bankName'] ?? '';
          }
          
          final skills = data['skills'] as List<dynamic>? ?? [];
          _skillsController.text = skills.join(', ');
          _specialtyController.text = data['specialty']?.toString() ?? '';
          _addressController.text = data['address']?.toString() ?? '';
          _pincodeController.text = data['pincode']?.toString() ?? '';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<String?> _pickDocumentOrPhoto(String fieldName, {bool isSelfie = false}) async {
    if (isSelfie) {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      return photo?.path;
    }

    final String? choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    'Upload $fieldName',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE0F2FE),
                    child: Icon(Icons.camera_alt_rounded, color: Color(0xFF0284C7)),
                  ),
                  title: const Text('Take Live Photo (Camera)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Capture directly with rear camera'),
                  onTap: () => Navigator.pop(sheetContext, 'camera'),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFDCFCE7),
                    child: Icon(Icons.photo_library_rounded, color: Color(0xFF16A34A)),
                  ),
                  title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Select an existing image from photos'),
                  onTap: () => Navigator.pop(sheetContext, 'gallery'),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFEF3C7),
                    child: Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFD97706)),
                  ),
                  title: const Text('Upload PDF / Document File', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Browse PDF, JPG, or PNG files'),
                  onTap: () => Navigator.pop(sheetContext, 'file'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (choice == null) return null;

    if (choice == 'camera') {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      return photo?.path;
    } else if (choice == 'gallery') {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      return image?.path;
    } else {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (result == null || result.files.isEmpty) return null;
      return result.files.first.path;
    }
  }

  Future<Map<String, dynamic>?> _uploadDocument(String fieldName, {bool isSelfie = false}) async {
    try {
      final filePath = await _pickDocumentOrPhoto(fieldName, isSelfie: isSelfie);
      if (filePath == null || filePath.isEmpty) return null;

      // Validate file size (25 MB limit)
      const int maxSizeBytes = 25 * 1024 * 1024;
      final fileSize = await File(filePath).length();
      if (fileSize > maxSizeBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File size exceeds the 25MB limit.')),
          );
        }
        return null;
      }

      final session = ref.read(authProvider);
      final api = ref.read(apiServiceProvider);
      final uploadUrl = Uri.parse('${api.baseUrl}/api/v2/upload');

      Map<String, dynamic>? finalResult;
      
      // Retry loop (3 attempts)
      for (int attempt = 1; attempt <= 3; attempt++) {
        try {
          setState(() {
            _isLoading = true;
            _uploadProgressText = "Uploading $fieldName: 0%";
          });

          final request = TrackedMultipartRequest(
            'POST',
            uploadUrl,
            onProgress: (bytes, totalBytes) {
              if (totalBytes > 0) {
                final percentage = (bytes / totalBytes * 100).toInt();
                setState(() {
                  _uploadProgressText = "Uploading $fieldName: $percentage%";
                });
              }
            },
          );

          request.headers['Authorization'] = 'Bearer ${session!.token}';
          final lowerPath = filePath.toLowerCase();
          MediaType kycContentType = MediaType('image', 'jpeg');
          if (lowerPath.endsWith('.png')) {
            kycContentType = MediaType('image', 'png');
          } else if (lowerPath.endsWith('.webp')) {
            kycContentType = MediaType('image', 'webp');
          } else if (lowerPath.endsWith('.pdf')) {
            kycContentType = MediaType('application', 'pdf');
          }
          request.files.add(await http.MultipartFile.fromPath(
            'file',
            filePath,
            contentType: kycContentType,
          ));

          final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
          final response = await http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 60));

          if (response.statusCode == 201 || response.statusCode == 200) {
            final data = json.decode(response.body);
            if (data['success'] == true) {
              finalResult = {
                'url': data['url'] ?? data['fileUrl'],
                'publicId': data['publicId'] ?? data['public_id'],
                'type': data['type'] ?? (filePath.toLowerCase().endsWith('.pdf') ? 'pdf' : 'image'),
                'uploadedAt': DateTime.now().toIso8601String(),
              };
              break; // Success! Break out of retry loop.
            }
          }
          throw Exception("Server returned status code ${response.statusCode}");
        } catch (e) {
          debugPrint("Upload attempt $attempt failed: $e");
          if (attempt == 3) {
            throw Exception("Failed to upload after 3 attempts: $e");
          }
          await Future.delayed(const Duration(seconds: 1)); // Delay before retry
        }
      }

      return finalResult;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload Error: $e')));
      }
      return null;
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitKyc() async {
    // Validate that all 6 required documents are uploaded
    if (_aadhaarFrontDoc == null ||
        _aadhaarBackDoc == null ||
        _panDoc == null ||
        _signatureDoc == null ||
        _bankProofDoc == null ||
        _selfieDoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload all 6 required KYC documents.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    _uploadProgressText = "Submitting KYC...";
    try {
      final session = ref.read(authProvider);
      final api = ref.read(apiServiceProvider);
      final url = Uri.parse('${api.baseUrl}/api/v2/kyc/submit');

      final body = {
        "aadhaarNumber": _aadhaarController.text,
        "panNumber": _panController.text,
        "bankDetails": {
          "accountName": _accNameController.text,
          "accountNumber": _accNoController.text,
          "ifscCode": _ifscController.text,
          "bankName": _bankNameController.text
        },
        "specialty": _specialtyController.text.trim(),
        "address": _addressController.text.trim(),
        "pincode": _pincodeController.text.trim(),
        "skills": _skillsController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        "kycDocuments": {
          "aadhaarFront": _aadhaarFrontDoc,
          "aadhaarBack": _aadhaarBackDoc,
          "panCard": _panDoc,
          "signature": _signatureDoc,
          "bankProof": _bankProofDoc,
          "selfie": _selfieDoc
        }
      };

      final response = await http.put(url, headers: {
        'Authorization': 'Bearer ${session!.token}',
        'Content-Type': 'application/json'
      }, body: json.encode(body));

      if (response.statusCode == 200) {
        await ref.read(authProvider.notifier).updateKycStatus('Submitted');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('KYC Submitted Successfully')));
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const ApprovalRequiredScreen()),
            (route) => false,
          );
        }
      } else {
        throw Exception(json.decode(response.body)['message'] ?? 'Submission failed');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildDocUploader(String title, Map<String, dynamic>? doc, Function(Map<String, dynamic>?) onUploaded, {bool isSelfie = false}) {
    final url = doc?['url'];
    final isPdf = doc?['type'] == 'pdf' || (url != null && url.toLowerCase().endsWith('.pdf'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        InkWell(
          onTap: _kycStatus == 'Approved' || _kycStatus == 'Submitted' ? null : () async {
            final uploadedDoc = await _uploadDocument(title, isSelfie: isSelfie);
            if (uploadedDoc != null) onUploaded(uploadedDoc);
          },
          child: Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey.shade50
            ),
            child: url != null && url.isNotEmpty
                ? (isPdf 
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.picture_as_pdf, color: Colors.red, size: 40),
                            SizedBox(height: 4),
                            Text("PDF Document", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red)),
                          ],
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(url, fit: BoxFit.contain),
                          if (isSelfie && _kycStatus != 'Approved' && _kycStatus != 'Submitted')
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Tap to Retake',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                        ],
                      ))
                : Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isSelfie ? Icons.camera_front_rounded : Icons.add_a_photo_outlined,
                          color: Colors.grey.shade600,
                          size: 32,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isSelfie ? 'Tap to Take Live Selfie' : 'Take Photo, Gallery or PDF',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool readOnly = _kycStatus == 'Approved' || _kycStatus == 'Submitted';

    return Scaffold(
      appBar: AppBar(title: const Text('Technician KYC')),
      body: _isLoading 
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  _uploadProgressText.isNotEmpty ? _uploadProgressText : "Loading...", 
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)
                ),
              ],
            ),
          )
        : SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStatusBanner(),
                const SizedBox(height: 24),
                
                const Text("Identity Documents", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                TextField(controller: _aadhaarController, decoration: const InputDecoration(labelText: 'Aadhaar Number'), enabled: !readOnly),
                const SizedBox(height: 16),
                _buildDocUploader("Aadhaar Front Image / PDF", _aadhaarFrontDoc, (doc) => setState(() => _aadhaarFrontDoc = doc)),
                _buildDocUploader("Aadhaar Back Image / PDF", _aadhaarBackDoc, (doc) => setState(() => _aadhaarBackDoc = doc)),
                
                TextField(controller: _panController, decoration: const InputDecoration(labelText: 'PAN Number'), enabled: !readOnly),
                const SizedBox(height: 16),
                _buildDocUploader("PAN Card Image / PDF", _panDoc, (doc) => setState(() => _panDoc = doc)),
                
                const SizedBox(height: 24),
                const Text("Bank Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                TextField(controller: _accNameController, decoration: const InputDecoration(labelText: 'Account Name'), enabled: !readOnly),
                TextField(controller: _accNoController, decoration: const InputDecoration(labelText: 'Account Number'), enabled: !readOnly),
                TextField(controller: _ifscController, decoration: const InputDecoration(labelText: 'IFSC Code'), enabled: !readOnly),
                TextField(controller: _bankNameController, decoration: const InputDecoration(labelText: 'Bank Name'), enabled: !readOnly),
                const SizedBox(height: 16),
                _buildDocUploader("Bank Proof (Cancelled Cheque / Passbook)", _bankProofDoc, (doc) => setState(() => _bankProofDoc = doc)),
                
                const SizedBox(height: 24),
                const Text("Selfie", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                _buildDocUploader("Selfie Image", _selfieDoc, (doc) => setState(() => _selfieDoc = doc), isSelfie: true),
                
                const SizedBox(height: 24),
                const Text("Professional Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                TextField(
                  controller: _specialtyController,
                  decoration: const InputDecoration(labelText: 'Primary Specialty', hintText: 'e.g. CCTV Technician, Electrician'),
                  enabled: !readOnly,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _skillsController, 
                  decoration: const InputDecoration(labelText: 'Skills (comma separated)', hintText: 'CCTV, Networking, Intercom'), 
                  enabled: !readOnly
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressController,
                  decoration: const InputDecoration(labelText: 'Address'),
                  enabled: !readOnly,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pincodeController,
                  decoration: const InputDecoration(labelText: 'Pincode'),
                  keyboardType: TextInputType.number,
                  enabled: !readOnly,
                ),
                const SizedBox(height: 16),
                _buildDocUploader("Digital Signature", _signatureDoc, (doc) => setState(() => _signatureDoc = doc)),
                
                const SizedBox(height: 32),
                if (!readOnly)
                  ElevatedButton(
                    onPressed: _submitKyc,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.blue.shade700
                    ),
                    child: const Text('Submit KYC Documents', style: TextStyle(fontSize: 16, color: Colors.white)),
                  )
              ],
            ),
          ),
    );
  }

  Widget _buildStatusBanner() {
    Color bgColor;
    Color textColor;
    String text;
    
    switch (_kycStatus) {
      case 'Approved':
        bgColor = Colors.green.shade100;
        textColor = Colors.green.shade800;
        text = "Your KYC is verified and approved.";
        break;
      case 'Submitted':
        bgColor = Colors.blue.shade100;
        textColor = Colors.blue.shade800;
        text = "Your KYC is under review by admin.";
        break;
      case 'Rejected':
        bgColor = Colors.red.shade100;
        textColor = Colors.red.shade800;
        text = "Your KYC was rejected: $_rejectionReason";
        break;
      default:
        bgColor = Colors.orange.shade100;
        textColor = Colors.orange.shade800;
        text = "Please complete your KYC to receive jobs.";
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
    );
  }
}

class TrackedMultipartRequest extends http.MultipartRequest {
  final void Function(int bytes, int totalBytes) onProgress;

  TrackedMultipartRequest(
    String method,
    Uri url, {
    required this.onProgress,
  }) : super(method, url);

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    final total = contentLength;
    int bytes = 0;

    final transformer = StreamTransformer<List<int>, List<int>>.fromHandlers(
      handleData: (List<int> data, EventSink<List<int>> sink) {
        bytes += data.length;
        onProgress(bytes, total);
        sink.add(data);
      },
    );

    return http.ByteStream(byteStream.transform(transformer));
  }
}
