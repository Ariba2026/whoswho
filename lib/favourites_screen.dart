
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'directory_models.dart';

class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({
    super.key,
    required this.onProfessionalTap,
    required this.onBusinessTap,
  });

  final Future<void> Function(Professional professional)
  onProfessionalTap;

  final Future<void> Function(Business business)
  onBusinessTap;

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<Professional> _professionals = [];
  List<Business> _businesses = [];

  String _readText(dynamic value) => value?.toString() ?? '';

  List<String> _readList(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }

    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'[,;\n]'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }

    return [];
  }

  Future<List<DocumentSnapshot<Map<String, dynamic>>>>
  _fetchProfiles(List<String> ids, String accountType) async {
    final uniqueIds = ids.toSet().toList();

    final snapshots = await Future.wait(
      uniqueIds.map(
            (id) => FirebaseFirestore.instance
            .collection('publicProfiles')
            .doc(id)
            .get(const GetOptions(source: Source.server)),
      ),
    );

    return snapshots.where((doc) {
      return doc.exists &&
          doc.data()?['accountType'] == accountType;
    }).toList();
  }

  Professional _toProfessional(
      DocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data()!;
    final rawProfile = data['professionalProfile'];
    final profile = rawProfile is Map
        ? Map<String, dynamic>.from(rawProfile)
        : <String, dynamic>{};

    final professions = _readList(profile['professions']);
    final profession = _readText(profile['profession']);

    return Professional(
      id: doc.id,
      email: _readText(profile['email']),
      name: _readText(profile['fullName']).isNotEmpty
          ? _readText(profile['fullName'])
          : _readText(data['fullName']),
      profession: professions.isNotEmpty
          ? professions.first
          : (profession.isNotEmpty ? profession : 'Professional'),
      skills: _readList(profile['skills']),
      services: _readList(profile['services']),
      country: _readText(profile['country']),
      region: _readText(profile['region']),
      city: _readText(profile['city']),
      address: _readText(profile['physicalAddress']),
      availability: _readText(profile['availability']),
      phone: _readText(profile['telephone']),
      whatsApp: _readText(profile['whatsApp']),
      positions: (profile['positions'] as List?)
          ?.map((item) {
        if (item is Map) {
          final title =
          (item['position'] ?? '').toString().trim();
          final organization =
          (item['organization'] ?? '').toString().trim();

          if (title.isEmpty) return '';

          return organization.isEmpty
              ? title
              : '$title\n$organization';
        }
        return item.toString().trim();
      })
          .where((item) => item.isNotEmpty)
          .toList() ??
          [],
      yearsOfExperience:
      _readText(profile['yearsOfExperience']),
      aboutMe: _readText(profile['aboutMe']),
      education: _readText(profile['education']),
      certifications: _readText(profile['certifications']),
      website: _readText(profile['website']),
      socialMedia: (profile['socialMedia'] as Map?)
          ?.map<String, String>(
            (key, value) => MapEntry(
          key.toString(),
          value.toString(),
        ),
      ) ??
          const {},
      additionalSocialMedia:
      (profile['additionalSocialMedia'] as List?)
          ?.whereType<Map>()
          .map(
            (item) => Map<String, String>.from(
          item.map(
                (key, value) => MapEntry(
              key.toString(),
              value.toString(),
            ),
          ),
        ),
      )
          .toList() ??
          const [],
    );
  }

  Business _toBusiness(
      DocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data()!;
    final rawProfile = data['businessProfile'];
    final profile = rawProfile is Map
        ? Map<String, dynamic>.from(rawProfile)
        : <String, dynamic>{};

    return Business(
      id: doc.id,
      email: _readText(profile['email']),
      name: _readText(profile['businessName']).isNotEmpty
          ? _readText(profile['businessName'])
          : _readText(data['fullName']),
      category: _readText(profile['businessCategory']).isNotEmpty
          ? _readText(profile['businessCategory'])
          : _readText(profile['category']),
      industry: _readText(profile['industry']),
      businessType:
      _readText(profile['customBusinessType']).isNotEmpty
          ? _readText(profile['customBusinessType'])
          : _readText(profile['businessType']),
      services: _readList(profile['services']),
      country: _readText(profile['country']),
      region: _readText(profile['region']),
      city: _readText(profile['city']),
      address: _readText(profile['physicalAddress']),
      availability: _readText(profile['availability']),
      phone: _readText(profile['telephone']),
      whatsApp: _readText(profile['whatsApp']),
      languages: _readText(profile['languages']),
      departments: _readText(profile['departments']),
      aboutUs: _readText(profile['aboutUs']),
      website: _readText(profile['website']),
      socialMedia: (profile['socialMedia'] as Map?)
          ?.map<String, String>(
            (key, value) => MapEntry(
          key.toString(),
          value.toString(),
        ),
      ) ??
          const {},
      additionalSocialMedia:
      (profile['additionalSocialMedia'] as List?)
          ?.whereType<Map>()
          .map(
            (item) => Map<String, String>.from(
          item.map(
                (key, value) => MapEntry(
              key.toString(),
              value.toString(),
            ),
          ),
        ),
      )
          .toList() ??
          const [],
      otherDetails: _readText(profile['otherDetails']),
    );
  }

  Future<void> _loadFavourites() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();

      final professionalIds =
          prefs.getStringList('favourite_professional_ids') ?? [];

      final businessIds =
          prefs.getStringList('favourite_business_ids') ?? [];

      final results = await Future.wait([
        _fetchProfiles(professionalIds, 'Professional'),
        _fetchProfiles(businessIds, 'Business'),
      ]);

      final professionals = results[0]
          .map((doc) => _toProfessional(doc))
          .toList();

      final businesses = results[1]
          .map((doc) => _toBusiness(doc))
          .toList();

      if (!mounted) return;

      setState(() {
        _professionals = professionals;
        _businesses = businesses;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
        'Unable to load favourites. Please try again.';
        _isLoading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _loadFavourites();
  }

  Future<void> _removeProfessional(Professional professional) async {
    final prefs = await SharedPreferences.getInstance();
    final ids =
        prefs.getStringList('favourite_professional_ids') ?? [];

    ids.remove(professional.id);

    await prefs.setStringList(
      'favourite_professional_ids',
      ids,
    );

    if (!mounted) return;

    setState(() {
      _professionals.removeWhere(
            (item) => item.id == professional.id,
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Professional removed from favourites.'),
      ),
    );
  }

  Future<void> _removeBusiness(Business business) async {
    final prefs = await SharedPreferences.getInstance();
    final ids =
        prefs.getStringList('favourite_business_ids') ?? [];

    ids.remove(business.id);

    await prefs.setStringList(
      'favourite_business_ids',
      ids,
    );

    if (!mounted) return;

    setState(() {
      _businesses.removeWhere(
            (item) => item.id == business.id,
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Business removed from favourites.'),
      ),
    );
  }

  String _location(String city, String region, String country) {
    return [city, region, country]
        .where((part) => part.trim().isNotEmpty)
        .toSet()
        .join(', ');
  }

  Future<void> _openProfessional(Professional professional) async {
    await widget.onProfessionalTap(professional);

    if (mounted) {
      await _loadFavourites();
    }
  }

  Future<void> _openBusiness(Business business) async {
    await widget.onBusinessTap(business);

    if (mounted) {
      await _loadFavourites();
    }
  }

  Widget _buildProfessionalsList() {
    if (_professionals.isEmpty) {
      return _emptyMessage('No favourite professionals yet.');
    }

    return RefreshIndicator(
      onRefresh: _loadFavourites,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _professionals.length,
        itemBuilder: (context, index) {
          final professional = _professionals[index];

          return Card(
            margin: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 5,
            ),
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.person),
              ),
              title: Text(
                professional.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                [
                  professional.profession,
                  _location(
                    professional.city,
                    professional.region,
                    professional.country,
                  ),
                ].where((part) => part.isNotEmpty).join('\n'),
              ),
              isThreeLine: true,
              onTap: () => _openProfessional(professional),
              trailing: IconButton(
                icon: const Icon(
                  Icons.favorite,
                  color: Colors.red,
                ),
                tooltip: 'Remove from favourites',
                onPressed: () =>
                    _removeProfessional(professional),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBusinessesList() {
    if (_businesses.isEmpty) {
      return _emptyMessage('No favourite businesses yet.');
    }

    return RefreshIndicator(
      onRefresh: _loadFavourites,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _businesses.length,
        itemBuilder: (context, index) {
          final business = _businesses[index];

          return Card(
            margin: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 5,
            ),
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.business),
              ),
              title: Text(
                business.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                [
                  business.category,
                  _location(
                    business.city,
                    business.region,
                    business.country,
                  ),
                ].where((part) => part.isNotEmpty).join('\n'),
              ),
              isThreeLine: true,
              onTap: () => _openBusiness(business),
              trailing: IconButton(
                icon: const Icon(
                  Icons.favorite,
                  color: Colors.red,
                ),
                tooltip: 'Remove from favourites',
                onPressed: () => _removeBusiness(business),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _emptyMessage(String message) {
    return RefreshIndicator(
      onRefresh: _loadFavourites,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 150),
          Icon(
            Icons.favorite_border,
            size: 55,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Favourites'),
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.person),
                text: 'Professionals',
              ),
              Tab(
                icon: Icon(Icons.business),
                text: 'Businesses',
              ),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(
          child: CircularProgressIndicator(),
        )
            : _errorMessage != null
            ? Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _errorMessage!,
              textAlign: TextAlign.center,
            ),
          ),
        )
            : TabBarView(
          children: [
            _buildProfessionalsList(),
            _buildBusinessesList(),
          ],
        ),
      ),
    );
  }
}
