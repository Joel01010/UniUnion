import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/repositories/refind_repository.dart';
import '../domain/entities/lost_found_post.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../chat/domain/poster_name.dart';
import '../../../core/services/location_service.dart';

class CreateLostFoundScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? extra; // Contains aiDraft, imagePath, type

  const CreateLostFoundScreen({super.key, this.extra});

  @override
  ConsumerState<CreateLostFoundScreen> createState() => _CreateLostFoundScreenState();
}

class _CreateLostFoundScreenState extends ConsumerState<CreateLostFoundScreen> {
  final _formKey = GlobalKey<FormState>();
  
  PostType _type = PostType.lost;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  
  String? _imagePath;
  ItemCategory _category = ItemCategory.other; // from the AI draft, if any
  bool _isLoading = false;
  double? _uploadProgress; // 0..1 while a photo uploads
  bool _isLoadingLocation = false;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    if (widget.extra != null) {
      if (widget.extra!['type'] != null) {
        _type = widget.extra!['type'];
      }
      if (widget.extra!['imagePath'] != null) {
        _imagePath = widget.extra!['imagePath'];
      }
      if (widget.extra!['aiDraft'] != null) {
        final draft = widget.extra!['aiDraft'] as Map<String, dynamic>;
        _titleController.text = draft['title'] ?? '';
        _descController.text = draft['description'] ?? '';
        final tags = draft['tags'] as List<String>?;
        if (tags != null) {
          _tagsController.text = tags.join(', ');
        }
        if (draft['category'] is ItemCategory) {
          _category = draft['category'] as ItemCategory;
        }
        if (draft['location'] != null) {
          _locationController.text = draft['location'];
        }
        if (draft['latitude'] != null) {
          _latitude = draft['latitude'];
        }
        if (draft['longitude'] != null) {
          _longitude = draft['longitude'];
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _detectLocation() async {
    setState(() => _isLoadingLocation = true);
    try {
      final locationService = ref.read(locationServiceProvider);
      final result = await locationService.getCurrentLocationWithAddress();
      setState(() {
        _locationController.text = result.address;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;
    
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in again to post a report.')),
      );
      return;
    }

    final hasImage = _imagePath != null;
    setState(() {
      _isLoading = true;
      _uploadProgress = hasImage ? 0 : null;
    });

    try {
      final repo = ref.read(reFindRepositoryProvider);
      final now = DateTime.now();
      // Generate the id first so the Storage folder and doc id match.
      final post = LostFoundPost(
        id: repo.newPostId(),
        authorId: user.uid,
        authorName: posterNameForNewPost(user.displayName),
        type: _type,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        category: _category,
        tags: _tagsController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        locationText: _locationController.text.trim(),
        geo: _latitude != null && _longitude != null 
            ? GeoPoint(_latitude!, _longitude!) 
            : null,
        status: PostStatus.open,
        dateTime: now,
        createdAt: now,
      );

      if (hasImage) {
        await repo.createPostWithImages(
          post,
          [File(_imagePath!)],
          onProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
        );
      } else {
        await repo.createPost(post);
      }
      
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        context.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Report posted!')),
        );
      }
    } on ReFindUploadException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report not posted. ${e.message}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't post your report. Check your connection and try again."),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _uploadProgress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryRed = Color(0xFFEF2D2D);
    
    return Scaffold(
      appBar: AppBar(title: const Text('Create Report')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_imagePath != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(_imagePath!), height: 200, fit: BoxFit.cover),
              ),
              const SizedBox(height: 16),
            ],
          
            SegmentedButton<PostType>(
              segments: const [
                ButtonSegment(value: PostType.lost, label: Text('Lost')),
                ButtonSegment(value: PostType.found, label: Text('Found')),
              ],
              selected: {_type},
              onSelectionChanged: (newSelection) {
                setState(() => _type = newSelection.first);
              },
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Blue Wallet',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descController,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _locationController,
              decoration: InputDecoration(
                labelText: 'Location',
                hintText: 'Where did you lose/find it?',
                border: const OutlineInputBorder(),
                suffixIcon: _isLoadingLocation
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.my_location, color: primaryRed),
                        onPressed: _detectLocation,
                        tooltip: 'Detect my location',
                      ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _tagsController,
              decoration: const InputDecoration(
                labelText: 'Tags',
                hintText: 'wallet, blue, leather',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryRed,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: primaryRed.withValues(alpha: 0.6),
                  disabledForegroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                              value: _uploadProgress,
                            ),
                          ),
                          if (_uploadProgress != null) ...[
                            const SizedBox(width: 12),
                            Text(
                              _uploadProgress! < 1
                                  ? 'Uploading photo ${(_uploadProgress! * 100).round()}%'
                                  : 'Posting...',
                            ),
                          ],
                        ],
                      )
                    : const Text('Submit Report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            if (_uploadProgress != null) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: _uploadProgress),
            ],
          ],
        ),
      ),
    );
  }
}
