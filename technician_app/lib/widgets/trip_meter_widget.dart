import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../models.dart';
import '../services/api_service.dart';
import '../services/shift_attendance_helper.dart';

class TripMeterWidget extends ConsumerStatefulWidget {
  final String? jobId;
  final List<Job>? jobs;
  final String? destinationAddress;
  final VoidCallback? onTripCompleted;

  const TripMeterWidget({
    super.key,
    this.jobId,
    this.jobs,
    this.destinationAddress,
    this.onTripCompleted,
  });

  @override
  ConsumerState<TripMeterWidget> createState() => _TripMeterWidgetState();
}

class _TripMeterWidgetState extends ConsumerState<TripMeterWidget> {
  Map<String, dynamic>? _activeTrip;
  double _ratePerKm = 5.0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadActiveTrip();
  }

  Future<void> _loadActiveTrip() async {
    try {
      final res = await ref.read(apiServiceProvider).getActiveTrip();
      if (!mounted) return;
      setState(() {
        _activeTrip = res['data'] as Map<String, dynamic>?;
        _ratePerKm = (res['ratePerKm'] as num?)?.toDouble() ?? 5.0;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStartTripSheet() async {
    final kmController = TextEditingController();
    final toController = TextEditingController(text: widget.destinationAddress ?? '');
    XFile? pickedPhoto;
    Uint8List? photoBytes;
    bool submitting = false;
    final List<Job> availableJobs = widget.jobs ?? const [];
    String? selectedJobId = widget.jobId;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Step A: Start Trip Meter',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Capture your vehicle odometer photo & enter Start KM (Rate: ₹${_ratePerKm.toStringAsFixed(1)}/km)',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  if (widget.jobId == null && availableJobs.isEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No active job/task found. Expenses and costs can only be booked against a created job/task in the system.',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else if (widget.jobId == null) ...[
                    DropdownButtonFormField<String>(
                      initialValue: selectedJobId,
                      isExpanded: true,
                      hint: const Text('Select Job / Work Order *', style: TextStyle(fontSize: 13)),
                      decoration: InputDecoration(
                        labelText: 'Link to Job / Work Order *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: availableJobs.map((j) {
                        final jobCode = (j.orderId != null && j.orderId!.isNotEmpty)
                            ? j.orderId!
                            : 'JOB-${j.id.substring(j.id.length > 4 ? j.id.length - 4 : 0).toUpperCase()}';
                        final label = j.customerName.isNotEmpty
                            ? '$jobCode — ${j.customerName} (${j.serviceName})'
                            : '$jobCode — ${j.serviceName}';
                        return DropdownMenuItem<String>(
                          value: j.id,
                          child: Text(label, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: submitting ? null : (val) => setSheetState(() => selectedJobId = val),
                    ),
                    const SizedBox(height: 14),
                  ],
                  GestureDetector(
                    onTap: submitting
                        ? null
                        : () async {
                            final photo = await ImagePicker().pickImage(
                              source: ImageSource.camera,
                              imageQuality: 75,
                              maxWidth: 1200,
                            );
                            if (photo != null) {
                              final bytes = await photo.readAsBytes();
                              setSheetState(() {
                                pickedPhoto = photo;
                                photoBytes = bytes;
                              });
                            }
                          },
                    child: Container(
                      width: double.infinity,
                      height: 140,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: photoBytes != null ? const Color(0xFF16A34A) : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: photoBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: Image.memory(photoBytes!, fit: BoxFit.cover, width: double.infinity),
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.speed_rounded, size: 36, color: Color(0xFF1E3A8A)),
                                SizedBox(height: 8),
                                Text(
                                  'Tap to Capture Start Odometer Photo',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A)),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: kmController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Start Odometer KM *',
                      hintText: 'e.g. 12450.5',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: toController,
                    decoration: InputDecoration(
                      labelText: 'Destination / To Location',
                      hintText: 'Site / Customer address',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: (submitting || selectedJobId == null || selectedJobId!.isEmpty)
                          ? null
                          : () async {
                              final startKm = double.tryParse(kmController.text.trim());
                              if (pickedPhoto == null || photoBytes == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please capture Start Odometer photo')),
                                );
                                return;
                              }
                              if (startKm == null || startKm < 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter a valid Start KM')),
                                );
                                return;
                              }
                              setSheetState(() => submitting = true);
                              try {
                                final gps = await ShiftAttendanceHelper.fetchCurrentGpsAndAddress();
                                final api = ref.read(apiServiceProvider);
                                final urls = await api.uploadFiles([
                                  {
                                    'bytes': photoBytes,
                                    'name': 'trip_start_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                  }
                                ]);
                                await api.startTrip(
                                  jobId: selectedJobId,
                                  fromLocation: gps.address,
                                  toLocation: toController.text.trim(),
                                  startKm: startKm,
                                  startMeterPhotoUrl: urls.first,
                                  startLocation: gps.toJson(),
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _loadActiveTrip();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Trip started! Odometer & GPS recorded.'),
                                      backgroundColor: Color(0xFF16A34A),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setSheetState(() => submitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed to start trip: $e')),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('START TRIP', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openEndTripSheet() async {
    if (_activeTrip == null) return;
    final startKm = (_activeTrip!['startKm'] as num?)?.toDouble() ?? 0.0;
    final kmController = TextEditingController();
    XFile? pickedPhoto;
    Uint8List? photoBytes;
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final endKm = double.tryParse(kmController.text.trim());
          final totalKm = (endKm != null && endKm >= startKm) ? (endKm - startKm) : 0.0;
          final allowance = (totalKm * _ratePerKm);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Step B: End Trip & Submit Allowance',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Start Odometer: ${startKm.toStringAsFixed(1)} km • Rate: ₹${_ratePerKm.toStringAsFixed(1)}/km',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: submitting
                        ? null
                        : () async {
                            final photo = await ImagePicker().pickImage(
                              source: ImageSource.camera,
                              imageQuality: 75,
                              maxWidth: 1200,
                            );
                            if (photo != null) {
                              final bytes = await photo.readAsBytes();
                              setSheetState(() {
                                pickedPhoto = photo;
                                photoBytes = bytes;
                              });
                            }
                          },
                    child: Container(
                      width: double.infinity,
                      height: 140,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: photoBytes != null ? const Color(0xFF16A34A) : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: photoBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: Image.memory(photoBytes!, fit: BoxFit.cover, width: double.infinity),
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.camera_alt_rounded, size: 36, color: Color(0xFFEA580C)),
                                SizedBox(height: 8),
                                Text(
                                  'Tap to Capture End Odometer Photo',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEA580C)),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: kmController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setSheetState(() {}),
                    decoration: InputDecoration(
                      labelText: 'End Odometer KM * (Min ${startKm.toStringAsFixed(1)})',
                      hintText: 'e.g. ${(startKm + 12).toStringAsFixed(1)}',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Distance', style: TextStyle(fontSize: 11, color: Color(0xFF166534))),
                            Text(
                              '${totalKm.toStringAsFixed(1)} km',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF14532D)),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Travel Allowance', style: TextStyle(fontSize: 11, color: Color(0xFF166534))),
                            Text(
                              '₹${allowance.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF15803D)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              final endKmVal = double.tryParse(kmController.text.trim());
                              if (pickedPhoto == null || photoBytes == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please capture End Odometer photo')),
                                );
                                return;
                              }
                              if (endKmVal == null || endKmVal < startKm) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('End KM must be >= ${startKm.toStringAsFixed(1)}')),
                                );
                                return;
                              }
                              setSheetState(() => submitting = true);
                              try {
                                final gps = await ShiftAttendanceHelper.fetchCurrentGpsAndAddress();
                                final api = ref.read(apiServiceProvider);
                                final urls = await api.uploadFiles([
                                  {
                                    'bytes': photoBytes,
                                    'name': 'trip_end_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                  }
                                ]);
                                final res = await api.endTrip(
                                  tripId: (_activeTrip!['_id'] ?? _activeTrip!['id']).toString(),
                                  endKm: endKmVal,
                                  endMeterPhotoUrl: urls.first,
                                  endLocation: gps.toJson(),
                                  toLocation: gps.address,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _loadActiveTrip();
                                widget.onTripCompleted?.call();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(res['message']?.toString() ?? 'Travel allowance submitted!'),
                                      backgroundColor: const Color(0xFF16A34A),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setSheetState(() => submitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed to end trip: $e')),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEA580C),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('END TRIP & SUBMIT EXPENSE', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox.shrink();
    }

    final hasActive = _activeTrip != null;
    final startKm = (_activeTrip?['startKm'] as num?)?.toDouble() ?? 0.0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasActive ? const Color(0xFFFFF7ED) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasActive ? const Color(0xFFFED7AA) : const Color(0xFFBFDBFE),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: hasActive ? const Color(0xFFEA580C) : const Color(0xFF1E3A8A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              hasActive ? Icons.two_wheeler_rounded : Icons.speed_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasActive ? 'Trip In Progress' : 'Vehicle Trip Meter',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: hasActive ? const Color(0xFF9A3412) : const Color(0xFF1E3A8A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasActive
                      ? 'Start KM: ${startKm.toStringAsFixed(1)} • Rate: ₹${_ratePerKm.toStringAsFixed(1)}/km'
                      : 'Log Start & End odometer for ₹${_ratePerKm.toStringAsFixed(1)}/km allowance',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: hasActive ? _openEndTripSheet : _openStartTripSheet,
            style: ElevatedButton.styleFrom(
              backgroundColor: hasActive ? const Color(0xFFEA580C) : const Color(0xFF1E3A8A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              hasActive ? 'End Trip' : 'Start Trip',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
