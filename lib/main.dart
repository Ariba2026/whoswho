import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'professional_profile_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'business_profile_screen.dart';
import 'social_media_wall.dart';
import 'sign_in_screen.dart';
import 'google_auth_service.dart';
import 'directory_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_app_update/in_app_update.dart';
import 'dart:async';
import 'favourites_screen.dart';

// Shared singular/plural normalization for WhosWho searches.
String normalizeSearchWord(String word) {
  word = word.trim().toLowerCase();

  const irregulars = {
    'people': 'person',
    'men': 'man',
    'women': 'woman',
    'children': 'child',
    'teeth': 'tooth',
    'feet': 'foot',
    'mice': 'mouse',
    'geese': 'goose',
  };

  if (irregulars.containsKey(word)) {
    return irregulars[word]!;
  }

  if (word == 'companies') return 'company';

  if (word.endsWith('ies') && word.length > 3) {
    return '${word.substring(0, word.length - 3)}y';
  }

  if (word.endsWith('sses') && word.length > 4) {
    return word.substring(0, word.length - 2);
  }

  if (word.endsWith('es') &&
      word.length > 3 &&
      (word.endsWith('ches') ||
          word.endsWith('shes') ||
          word.endsWith('xes') ||
          word.endsWith('zes'))) {
    return word.substring(0, word.length - 2);
  }

  if (word.endsWith('s') &&
      !word.endsWith('ss') &&
      word.length > 1) {
    return word.substring(0, word.length - 1);
  }

  return word;
}

void main() async {

  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const WhosWhoApp());
}

class WhosWhoApp extends StatelessWidget {
  const WhosWhoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'WhosWho',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
        ),
        useMaterial3: true,
      ),
      home: const AppUpdateGate(
        child: AuthGate(),
      ),
    );
  }
}

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final TextEditingController _searchController =
      TextEditingController();

  List<String> _searchSuggestions = [];
  bool _isLoadingSuggestions = false;

  List<Map<String, dynamic>> _cachedSearchProfiles = [];
  bool _hasLoadedSearchProfiles = false;

  void _submitSearch() {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DirectorySearchResultsScreen(
          searchQuery: query,
        ),
      ),
    );
  }


  Future<void> _loadSearchSuggestions(String input) async {
    final query = input.trim().toLowerCase();

    if (query.isEmpty) {
      setState(() {
        _searchSuggestions = [];
        _isLoadingSuggestions = false;
      });
      return;
    }

    if (!_hasLoadedSearchProfiles) {
      setState(() {
        _isLoadingSuggestions = true;
      });

      try {
        final results = await Future.wait([
          FirebaseFirestore.instance
              .collection('publicProfiles')
              .where('accountType', isEqualTo: 'Professional')
              .get(const GetOptions(source: Source.server)),
          FirebaseFirestore.instance
              .collection('publicProfiles')
              .where('accountType', isEqualTo: 'Business')
              .get(),
        ]);

        _cachedSearchProfiles = [
          for (final snapshot in results)
            for (final doc in snapshot.docs) doc.data(),
        ];

        _hasLoadedSearchProfiles = true;
      } catch (_) {
        if (!mounted) return;

        setState(() {
          _searchSuggestions = [];
          _isLoadingSuggestions = false;
        });
        return;
      }
    }

    final Set<String> suggestions = {};

    void addSuggestion(dynamic value) {
      if (value == null) return;

      if (value is List) {
        for (final item in value) {
          addSuggestion(item);
        }
        return;
      }

      if (value is Map) {
        for (final item in value.values) {
          addSuggestion(item);
        }
        return;
      }

      final text = value.toString().trim();
      if (text.isEmpty) return;

      for (final part in text.split(RegExp(r'[,;\n]'))) {
        final item = part.trim();

        if (item.isNotEmpty &&
            (item.toLowerCase().startsWith(query) ||
                item.toLowerCase().split(RegExp(r'[^a-z0-9]+')).any(
                      (word) =>
                  normalizeSearchWord(word) ==
                      normalizeSearchWord(query),
                ))) {
          suggestions.add(item);
        }
      }
    }

    for (final data in _cachedSearchProfiles) {
      addSuggestion(data['fullName']);

      for (final key in [
        'professionalProfile',
        'businessProfile',
      ]) {
        final profile = data[key];

        if (profile is Map) {
          for (final field in [
            'fullName',
            'profession',
            'professions',
            'skills',
            'services',
            'country',
            'region',
            'city',
            'physicalAddress',
            'streetName',
            'businessName',
            'businessCategory',
            'category',
            'industry',
            'businessType',
            'customBusinessType',
          ]) {
            addSuggestion(profile[field]);
          }
        }
      }
    }

    if (!mounted) return;

    setState(() {
      _searchSuggestions = suggestions.toList()..sort();
      _isLoadingSuggestions = false;
    });
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 25),

              // App logo
              Center(
                child: Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.people_alt_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                'WhosWho',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1565C0),
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Discover People. Find Services. Connect.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                ),
              ),

              const SizedBox(height: 24),


// Search box

              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  _loadSearchSuggestions(value);
                },
                onSubmitted: (_) => _submitSearch(),
                decoration: InputDecoration(
                  hintText: 'Search people or services',
                  prefixIcon: IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: _submitSearch,
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear, size: 24),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),

              ),
              if (_isLoadingSuggestions)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_searchSuggestions.isNotEmpty &&
                  _searchController.text.trim().isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _searchSuggestions.length > 6
                        ? 6
                        : _searchSuggestions.length,
                    separatorBuilder: (context, index) =>
                    const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final suggestion = _searchSuggestions[index];

                      return ListTile(
                        dense: true,
                        title: Text(suggestion),
                        onTap: () {
                          _searchController.text = suggestion;
                          _searchSuggestions = [];
                          _submitSearch();
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 22),


              // Browse Directory
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DirectoryScreen(),
                      ),
                    );
                  },

                  icon: const Icon(Icons.explore_outlined),
                  label: const Text(
                    'Browse Directory',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),

              // My Favourites button
              Card(
                elevation: 2,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: const Icon(
                    Icons.favorite,
                    color: Colors.red,
                    size: 28,
                  ),
                  title: const Text(
                    'My Favourites',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: const Text(
                    'View your saved professionals and businesses',
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 17),
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) => FavouritesScreen(
                          onProfessionalTap: (professional) async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ProfessionalProfileScreen(
                                  professional: professional,
                                ),
                              ),
                            );
                          },
                          onBusinessTap: (business) async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => BusinessProfileScreen(
                                  business: business,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 28),

              const Divider(),

              const SizedBox(height: 20),

              const Text(
                'Are you already a member?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                ),
              ),

              const SizedBox(height: 12),

              OutlinedButton(

                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SignInScreen(
                        onProfessionalTap: (screenContext, professional) {
                          Navigator.push(
                            screenContext,
                            MaterialPageRoute(
                              builder: (_) => ProfessionalProfileScreen(
                                professional: professional,
                              ),
                            ),
                          );
                        },
                        onBusinessTap: (screenContext, business) {
                          Navigator.push(
                            screenContext,
                            MaterialPageRoute(
                              builder: (_) => BusinessProfileScreen(
                                business: business,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  side: const BorderSide(
                    color: Color(0xFF1565C0),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Sign In',
                  style: TextStyle(
                    fontSize: 16,
                    color: Color(0xFF1565C0),
                  ),
                ),
              ),

              const SizedBox(height: 12),

          TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CreateAccountScreen(),
                ),
              );
            },
            child: const Text(
              'Create an Account',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1565C0),
              ),
            ),
          ),

              const SizedBox(height: 20),

              const Text(
                'Find professionals and service providers around you '
                'or anywhere in the world.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.black45,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class DirectorySearchResultsScreen extends StatefulWidget {
  final String searchQuery;

  const DirectorySearchResultsScreen({
    super.key,
    required this.searchQuery,
  });

  @override
  State<DirectorySearchResultsScreen> createState() =>
      _DirectorySearchResultsScreenState();
}

class _DirectorySearchResultsScreenState
    extends State<DirectorySearchResultsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Professional> _professionals = [];
  Map<String, Map<String, dynamic>> _professionalExtraFields = {};
  List<Business> _businesses = [];

  @override
  void initState() {
    super.initState();
    _loadSearchResults();
  }

  Future<void> _loadSearchResults() async {
    try {
      final results = await Future.wait([
        FirebaseFirestore.instance
            .collection('publicProfiles')
            .where('accountType', isEqualTo: 'Professional')
            .get(const GetOptions(source: Source.server)),
        FirebaseFirestore.instance
            .collection('publicProfiles')
            .where('accountType', isEqualTo: 'Business')
            .get(const GetOptions(source: Source.server)),
      ]);
      if (!mounted) return;


      final query = widget.searchQuery.trim().toLowerCase();

      String readText(dynamic value) => value?.toString() ?? '';

      List<String> readList(dynamic value) {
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

      bool matchesSearch(List<String> searchableFields) {
        final searchTerms = query
            .split(RegExp(r'\s+in\s+|,'))
            .map((term) => term.trim().toLowerCase())
            .where((term) => term.isNotEmpty)
            .toList();

        String singularize(String word) {
          const irregulars = {
            'people': 'person',
            'men': 'man',
            'women': 'woman',
            'children': 'child',
            'teeth': 'tooth',
            'feet': 'foot',
            'mice': 'mouse',
            'geese': 'goose',
          };

          if (irregulars.containsKey(word)) {
            return irregulars[word]!;
          }

          if (word == 'companies') return 'company';

          if (word.endsWith('ies') && word.length > 3) {
            return '${word.substring(0, word.length - 3)}y';
          }

          if (word.endsWith('sses') && word.length > 4) {
            return word.substring(0, word.length - 2);
          }

          if (word.endsWith('es') &&
              word.length > 3 &&
              (word.endsWith('ches') ||
                  word.endsWith('shes') ||
                  word.endsWith('xes') ||
                  word.endsWith('zes') ||
                  word.endsWith('sses'))) {
            return word.substring(0, word.length - 2);
          }

          if (word.endsWith('s') &&
              !word.endsWith('ss') &&
              word.length > 1) {
            return word.substring(0, word.length - 1);
          }

          return word;
        }

        return searchTerms.every((term) {
          final normalizedTerm = singularize(term);

          return searchableFields.any((field) {
            final normalizedField = field.toLowerCase();

            final fieldWords = normalizedField.split(
              RegExp(r'[^a-z0-9]+'),
            );

            return normalizedField.contains(term) ||
                normalizedField.contains(normalizedTerm) ||
                fieldWords.any((word) =>
                singularize(word) == normalizedTerm);
          });
        });
      }


      _professionalExtraFields = {
        for (final doc in results[0].docs)
          doc.id: Map<String, dynamic>.from(
            doc.data()['professionalProfile'] is Map
                ? doc.data()['professionalProfile'] as Map
                : <String, dynamic>{},
          ),
      };

      final professionals = results[0].docs.map<Professional>((doc) {
        final data = doc.data();
        final rawProfile = data['professionalProfile'];
        final profile = rawProfile is Map
            ? Map<String, dynamic>.from(rawProfile)
            : <String, dynamic>{};

        final professions = readList(profile['professions']);
        final profession = readText(profile['profession']);

        return Professional(
          id: doc.id,
          email: readText(profile['email']),
          name: readText(profile['fullName']).isNotEmpty
              ? readText(profile['fullName'])
              : readText(data['fullName']),
          profession: professions.isNotEmpty
              ? professions.first
              : (profession.isNotEmpty ? profession : 'Professional'),

          skills: readList(profile['skills']),
          services: readList(profile['services']),
          country: readText(profile['country']),
          region: readText(profile['region']),
          city: readText(profile['city']),
          address: readText(profile['physicalAddress']),
          availability: readText(profile['availability']),
          phone: readText(profile['telephone']),
          whatsApp: readText(profile['whatsApp']),
          positions: (profile['positions'] as List?)
              ?.map((item) {
            if (item is Map) {
              final title = (item['position'] ?? '').toString().trim();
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
          yearsOfExperience: readText(profile['yearsOfExperience']),
          aboutMe: readText(profile['aboutMe']),
          education: readText(profile['education']),
          certifications: readText(profile['certifications']),
          website: readText(profile['website']),
          socialMedia: (profile['socialMedia'] as Map?)?.map<String, String>(
                (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
              const {},
          additionalSocialMedia:
          (profile['additionalSocialMedia'] as List?)
              ?.whereType<Map>()
              .map((item) => Map<String, String>.from(
            item.map((key, value) =>
                MapEntry(key.toString(), value.toString())),
          ))
              .toList() ??
              const [],

        );
      }).where((person) {
        final profile = results[0].docs
            .firstWhere((doc) => doc.id == person.id)
            .data()['professionalProfile'];

        final professionalProfile = profile is Map
            ? Map<String, dynamic>.from(profile)
            : <String, dynamic>{};

        return matchesSearch([
          readText(professionalProfile['salutation']),
          person.name,
          readText(professionalProfile['streetName']),
          person.profession,
          ...person.skills,
          ...person.services,
          person.country,
          person.region,
          person.city,
          person.address,
        ]);
      }).toList();

      final businesses = results[1].docs.map<Business>((doc) {
        final data = doc.data();
        final rawProfile = data['businessProfile'];
        final profile = rawProfile is Map
            ? Map<String, dynamic>.from(rawProfile)
            : <String, dynamic>{};


        return Business(
          id: doc.id,
          email: readText(profile['email']),
          name: readText(profile['businessName']).isNotEmpty
              ? readText(profile['businessName'])
              : readText(data['fullName']),
          category: readText(profile['businessCategory']).isNotEmpty
              ? readText(profile['businessCategory'])
              : readText(profile['category']),
          industry: readText(profile['industry']),
          businessType: readText(profile['customBusinessType']).isNotEmpty
              ? readText(profile['customBusinessType'])
              : readText(profile['businessType']),
          services: readList(profile['services']),
          country: readText(profile['country']),
          region: readText(profile['region']),
          city: readText(profile['city']),
          address: readText(profile['physicalAddress']),
          availability: readText(profile['availability']),
          phone: readText(profile['telephone']),
          whatsApp: readText(profile['whatsApp']),
          languages: readText(profile['languages']),
          departments: readText(profile['departments']),
          aboutUs: readText(profile['aboutUs']),
          website: readText(profile['website']),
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
          otherDetails: readText(profile['otherDetails']),
        );

      }).where((business) {
        return matchesSearch([
          business.name,
          business.category,
          business.industry,
          business.businessType,
          ...business.services,
          business.country,
          business.region,
          business.city,
          business.address,
          business.departments,
          business.aboutUs,
          business.languages,
        ]);
      }).toList();

      setState(() {
        _professionals = professionals;
        _businesses = businesses;
        _isLoading = false;
      });
} catch (e) {
if (!mounted) return;
setState(() {
_professionals = [];
_businesses = [];
_professionalExtraFields = {};
_errorMessage = 'Unable to load search results. Please try again.';
_isLoading = false;
});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Search: ${widget.searchQuery}'),
      ),

        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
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
            : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_professionals.isNotEmpty) ...[
              const Text(
                'Professionals',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ..._professionals.map(
                    (professional) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person),
                    ),

                    title: Text(
                      [
                        _professionalExtraFields[professional.id]?['salutation']
                            ?.toString()
                            .trim() ??
                            '',
                        professional.name,
                      ].where((value) => value.isNotEmpty).join(' '),
                    ),
                    subtitle: Text(
                      [
                        professional.profession,
                        _professionalExtraFields[professional.id]?['streetName']
                            ?.toString()
                            .trim() ??
                            '',
                      ].where((value) => value.isNotEmpty).join('\n'),
                    ),

                    trailing: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ProfessionalProfileScreen(
                              professional: professional,
                            ),
                          ),
                        );
                      },
                      child: const Text('View Profile'),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProfessionalProfileScreen(
                            professional: professional,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (_businesses.isNotEmpty) ...[
              const Text(
                'Businesses',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ..._businesses.map(
    (business) => Card(
    child: ListTile(
    leading: const CircleAvatar(
    child: Icon(Icons.business),
    ),
    title: Text(business.name),
    subtitle: Text(business.category),
    trailing: TextButton(
    onPressed: () {
    Navigator.push(
    context,
    MaterialPageRoute(
    builder: (context) => BusinessProfileScreen(
    business: business,
    ),
    ),
    );
    },
    child: const Text('View Business'),
    ),
    onTap: () {
    Navigator.push(
    context,
    MaterialPageRoute(
    builder: (context) => BusinessProfileScreen(
    business: business,
    ),
    ),
    );
    },
    ),
    ),
              ),
            ],

            if (_professionals.isEmpty && _businesses.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(
                  child: Text(
                    'No matching professionals or businesses found.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
    );
  }
}


class DirectoryScreen extends StatelessWidget {
  const DirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WhosWho Directory'),
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Find People & Services',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Discover professionals, service providers and businesses.',
            style: TextStyle(
              fontSize: 15,
              color: Colors.black54,
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Browse Categories',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          _categoryCard(
            icon: Icons.work_outline,
            title: 'Professionals',
            subtitle: 'Find qualified professionals',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ProfessionalsDirectoryScreen(),
                ),
              );
            },
          ),

          _categoryCard(
            icon: Icons.business_outlined,
            title: 'Businesses',
            subtitle: 'Discover businesses and organizations',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BusinessesDirectoryScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _categoryCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 8,
        ),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE3F2FD),
          child: Icon(
            icon,
            color: const Color(0xFF1565C0),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}

class ProfessionalsDirectoryScreen extends StatefulWidget {
  final String initialSearch;

  const ProfessionalsDirectoryScreen({
    super.key,
    this.initialSearch = '',
  });
  @override
  State<ProfessionalsDirectoryScreen> createState() =>
      _ProfessionalsDirectoryScreenState();
}

class _ProfessionalsDirectoryScreenState
    extends State<ProfessionalsDirectoryScreen> {
  final TextEditingController searchController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  List<Professional> searchResults = [];
  bool _isLoading = false;
  String? _loadError;
  List<Professional> _allProfessionals = [];

  bool hasSearched = false;
  @override
  void initState() {
    super.initState();

    searchController.text = widget.initialSearch;

    _loadProfessionals();
  }

  Future<void> _loadProfessionals() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
        .collection('publicProfiles')
        .where('accountType', isEqualTo: 'Professional')
        .get(const GetOptions(source: Source.server));

      final professionals = snapshot.docs.map((doc) {
        final data = doc.data();
        final rawProfile = data['professionalProfile'];

        final Map<String, dynamic> profile =
        rawProfile is Map<String, dynamic>
            ? rawProfile
            : <String, dynamic>{};

        String readText(dynamic value) {
          return value == null ? '' : value.toString().trim();
        }

        List<String> readList(dynamic value) {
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

        final professions = readList(profile['professions']);
        final profileName = readText(profile['fullName']);

        return Professional(
          id: doc.id,
          email: readText(profile['email']),
          name: profileName.isNotEmpty
              ? profileName
              : readText(data['fullName']),
          profession: professions.isNotEmpty
              ? professions.first
              : 'Professional',
          skills: readList(profile['skills']),
          services: readList(profile['services']),
          country: readText(profile['country']),
          region: readText(profile['region']),
          city: readText(profile['city']),
          availability: readText(profile['availability']),
          phone: readText(profile['telephone']),
          whatsApp: readText(profile['whatsApp']),
          positions: (profile['positions'] as List?)
              ?.map((item) {
            if (item is Map) {
              final title = (item['position'] ?? '').toString().trim();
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
          yearsOfExperience: readText(profile['yearsOfExperience']),
          aboutMe: readText(profile['aboutMe']),
          education: readText(profile['education']),
          certifications: readText(profile['certifications']),
          website: readText(profile['website']),

          socialMedia:
          (profile['socialMedia'] as Map?)
              ?.map(
                (key, value) => MapEntry(
              key.toString(),
              value.toString(),
            ),
          )
              .cast<String, String>() ??
              {},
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
              [],
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        _allProfessionals = professionals;
        searchResults = professionals;
        hasSearched = true;
      });

      if (widget.initialSearch.trim().isNotEmpty) {
        _searchProfessionals();
      }
  } catch (e) {
  if (!mounted) return;

  setState(() {
  _allProfessionals = [];
  searchResults = [];
  hasSearched = true;
  _loadError = 'Could not load professionals. Please check your internet connection.';
  });
  } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }


  void _searchProfessionals() {
    final searchText = searchController.text.trim().toLowerCase();
    final locationText = locationController.text.trim().toLowerCase();

    final results = _allProfessionals.where((professional) {
      final professionalMatches = searchText.isEmpty ||
          professional.name.toLowerCase().contains(searchText) ||
          professional.profession.toLowerCase().contains(searchText) ||
          professional.skills.any(
                (skill) => skill.toLowerCase().contains(searchText),
          ) ||
      professional.services.any(
      (service) => service.toLowerCase().contains(searchText),
      );

      final locationMatches = locationText.isEmpty ||
          professional.country.toLowerCase().contains(locationText) ||
          professional.region.toLowerCase().contains(locationText) ||
          professional.city.toLowerCase().contains(locationText);

      return professionalMatches && locationMatches;
    }).toList();

    setState(() {
      searchResults = results;
      hasSearched = true;
    });
  }

  Widget _buildProfessionalCard(Professional professional) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ProfessionalProfileScreen(
                    professional: professional,
                  ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                professional.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                professional.profession,
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${professional.country} · '
                          '${professional.region} · '
                          '${professional.city}',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                'Skills: ${professional.skills.join(', ')}',
                style: const TextStyle(
                  fontSize: 14,
                ),
              ),

              if (professional.availability == 'Remote') ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(
                      Icons.public,
                      size: 18,
                    ),
                    SizedBox(width: 4),
                    Text('Availability: Remote'),
                  ],
                ),
              ] else if (professional.availability == 'On-site') ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 18,
                    ),
                    SizedBox(width: 4),
                    Text('Availability: On-site'),
                  ],
                ),
              ],

              const SizedBox(height: 12),

              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Profile',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Professionals'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Find Qualified Professionals',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Browse professionals and discover people with the skills and expertise you need.',
            style: TextStyle(
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 20),

          // Professional / Service Search
          TextField(
            controller: searchController,
            onChanged: (value) {
              _searchProfessionals();
            },
            decoration: InputDecoration(
              hintText: 'Search professionals, skills or services',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  searchController.clear();
                },
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Location Search
          const Text(
            'Location',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          TextField(
            controller: locationController,
            decoration: InputDecoration(
              hintText: 'Search country, county, city or town',
              prefixIcon: const Icon(Icons.location_on_outlined),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  locationController.clear();
                },
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Search Button
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _searchProfessionals,
              icon: const Icon(Icons.search),
              label: const Text(
                'Find Professionals',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ),

          const SizedBox(height: 28),

          // Results area
          const Text(
            'Professionals',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),


          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (_loadError != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _loadError!,
                style: const TextStyle(color: Colors.red),
              ),
            )
          else if (!hasSearched)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.people_outline, size: 48),
                    SizedBox(height: 10),
                    Text(
                      'Search for a professional, skill or service.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              )
            else if (searchResults.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.search_off, size: 48),
                      SizedBox(height: 10),
                      Text(
                        'No professionals found.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Try changing your search or location.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...searchResults.map(
                      (professional) => _buildProfessionalCard(professional),
                ),
        ],
      ),
    );
  }
}

class BusinessesDirectoryScreen extends StatefulWidget {
  const BusinessesDirectoryScreen({super.key});

  @override
  State<BusinessesDirectoryScreen> createState() =>
      _BusinessesDirectoryScreenState();
}

class _BusinessesDirectoryScreenState
    extends State<BusinessesDirectoryScreen> {
  final TextEditingController searchController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  List<Business> searchResults = [];

  bool hasSearched = false;
  bool _isLoading = false;
  String? _loadError;

  Future<void> _searchBusinesses() async {
    final searchText = searchController.text.trim().toLowerCase();
    final locationText = locationController.text.trim().toLowerCase();

    setState(() {
      _isLoading = true;
      _loadError = null;
      hasSearched = true;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('publicProfiles')
          .where('accountType', isEqualTo: 'Business')
          .get(const GetOptions(source: Source.server));

      final results = snapshot.docs
          .map((doc) {
        final data = doc.data();
        final profile = Map<String, dynamic>.from(
          data['businessProfile'] ?? {},
        );

        return Business(
          id: doc.id,
          email: profile['email']?.toString() ?? '',
          name: profile['businessName']?.toString() ??
              data['fullName']?.toString() ??
              '',
          category: profile['businessCategory']?.toString() ??
              profile['category']?.toString() ??
              '',
          services: (profile['services'] ?? '')
              .toString()
              .split(RegExp(r'[,;\n]'))
              .map((service) => service.trim())
              .where((service) => service.isNotEmpty)
              .toList(),
          country: profile['country']?.toString() ?? '',
          region: profile['region']?.toString() ?? '',
          city: profile['city']?.toString() ?? '',
          address: profile['physicalAddress']?.toString() ?? '',
          availability: profile['availability']?.toString() ?? '',
          phone: profile['telephone']?.toString() ?? '',
          industry: profile['industry']?.toString() ?? '',
          businessType: profile['businessType']?.toString() ?? '',
          whatsApp: profile['whatsApp']?.toString() ?? '',
          languages: profile['languages']?.toString() ?? '',
          departments: profile['departments']?.toString() ?? '',
          aboutUs: profile['aboutUs']?.toString() ?? '',
          website: profile['website']?.toString() ?? '',
          socialMedia: (profile['socialMedia'] as Map?)?.map<String, String>(
                (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
              const {},
          additionalSocialMedia:
          (profile['additionalSocialMedia'] as List?)
              ?.whereType<Map>()
              .map((item) => Map<String, String>.from(
            item.map((key, value) =>
                MapEntry(key.toString(), value.toString())),
          ))
              .toList() ??
              const [],
        );
      })
          .where((business) {

        final businessMatches = searchText.isEmpty ||
            business.name.toLowerCase().contains(searchText) ||
            business.category.toLowerCase().contains(searchText) ||
            business.industry.toLowerCase().contains(searchText) ||
            business.services.any(
                  (service) => service.toLowerCase().contains(searchText),
            );

        final locationMatches = locationText.isEmpty ||
            business.country.toLowerCase().contains(locationText) ||
            business.region.toLowerCase().contains(locationText) ||
            business.city.toLowerCase().contains(locationText);

        return businessMatches && locationMatches;
      })
          .toList();

      if (!mounted) return;

      setState(() {
        searchResults = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        searchResults = [];
        _isLoading = false;
        _loadError = 'Unable to load businesses. Please try again.';
      });
    }
  }

  Widget _buildBusinessCard(Business business) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  BusinessProfileScreen(
                    business: business,
                  ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                business.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                business.category,
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${business.country} · '
                          '${business.region} · '
                          '${business.city}',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                'Services: ${business.services.join(', ')}',
                style: const TextStyle(
                  fontSize: 14,
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  Icon(
                    business.availability == 'Remote'
                        ? Icons.public
                        : Icons.location_on,
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Availability: ${business.availability}',
                  ),
                ],
              ),

              const SizedBox(height: 12),

              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Business',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Businesses'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: searchController,
              decoration: InputDecoration(
                labelText: 'Search businesses, category or services',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    searchController.clear();
                  },
                ),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _searchBusinesses(),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: locationController,
              decoration: const InputDecoration(
                labelText: 'Country, region or city',
                prefixIcon: Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _searchBusinesses(),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _searchBusinesses,
                icon: const Icon(Icons.search),
                label: const Text('Search Businesses'),
              ),
            ),

            const SizedBox(height: 16),

            Expanded(
              child: hasSearched
                  ? searchResults.isEmpty
                  ? const Center(
                child: Text(
                  'No businesses found.',
                  style: TextStyle(fontSize: 16),
                ),
              )
                  : ListView.builder(
                itemCount: searchResults.length,
                itemBuilder: (context, index) {
                  return _buildBusinessCard(
                    searchResults[index],
                  );
                },
              )
                  : const Center(
                child: Text(
                  'Search for a business, category or service.',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BusinessProfileScreen extends StatefulWidget {
  final Business business;

  const BusinessProfileScreen({
    super.key,
    required this.business,
  });

  @override
  State<BusinessProfileScreen> createState() =>
      _BusinessProfileScreenState();
}

class _BusinessProfileScreenState
    extends State<BusinessProfileScreen> {
  bool isFavourite = false;
  @override
  void initState() {
    super.initState();
    _loadFavourite();
  }

  Future<void> _loadFavourite() async {
    final prefs = await SharedPreferences.getInstance();
    final favourites =
        prefs.getStringList('favourite_business_ids') ?? [];

    if (!mounted) return;

    setState(() {
      isFavourite = favourites.contains(widget.business.id);
    });
  }

  Future<void> _toggleFavourite() async {
    final prefs = await SharedPreferences.getInstance();
    final favourites =
        prefs.getStringList('favourite_business_ids') ?? [];

    if (isFavourite) {
      favourites.remove(widget.business.id);
    } else if (!favourites.contains(widget.business.id)) {
      favourites.add(widget.business.id);
    }

    await prefs.setStringList(
      'favourite_business_ids',
      favourites,
    );

    if (!mounted) return;

    setState(() {
      isFavourite = !isFavourite;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isFavourite
              ? 'Business added to favourites.'
              : 'Business removed from favourites.',
        ),
      ),
    );
  }


  void _contactBusiness() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.phone),
                title: const Text('Call Business'),
                onTap: () async {
                  Navigator.pop(context);

                  final Uri phoneUri = Uri(
                    scheme: 'tel',
                    path: widget.business.phone,
                  );

                  try {
                    await launchUrl(phoneUri);
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Unable to open the phone dialer.',
                        ),
                      ),
                    );
                  }
                },
              ),

              ListTile(
                leading: const Icon(Icons.chat, color: Colors.green),
                title: const Text('WhatsApp'),
                onTap: () async {
                  Navigator.pop(context);

                  final whatsappNumber = widget.business.whatsApp
                      .replaceAll(RegExp(r'[^0-9]'), '');

                  if (whatsappNumber.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'WhatsApp number is not available.',
                        ),
                      ),
                    );
                    return;
                  }

                  final Uri whatsappUri = Uri.parse(
                    'https://wa.me/$whatsappNumber',
                  );

                  try {
                    await launchUrl(
                      whatsappUri,
                      mode: LaunchMode.externalApplication,
                    );
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Unable to open WhatsApp.'),
                      ),
                    );
                  }
                },
              ),

              ListTile(
                leading: const Icon(Icons.email),
                title: const Text('Email Business'),
                onTap: () async {
                  Navigator.pop(context);

                  final Uri emailUri = Uri(
                    scheme: 'mailto',
                    path: widget.business.email,
                  );

                  try {
                    await launchUrl(emailUri);
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Unable to open the email app.',
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final business = widget.business;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Profile'),
        actions: [
          IconButton(
            onPressed: _toggleFavourite,
            icon: Icon(
              isFavourite
                  ? Icons.favorite
                  : Icons.favorite_border,
            ),
            tooltip: 'Favourite',
          ),
        ],
      ),
        body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
    child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
    Text(
    business.name,
    style: const TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 6),

    Text(
    business.category,
    style: const TextStyle(
    fontSize: 18,
    ),
    ),

    if (business.industry.isNotEmpty) ...[
    const SizedBox(height: 6),
    Text(
    business.industry,
    style: const TextStyle(
    fontSize: 16,
    ),
    ),
    ],

    if (business.businessType.isNotEmpty) ...[
    const SizedBox(height: 16),
    const Text(
    'Business Type',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),
    const SizedBox(height: 6),
    Text(
    business.businessType,
    style: const TextStyle(fontSize: 16),
    ),
    ],

    const SizedBox(height: 20),

    const Text(
    'Location',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 6),

    Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
    const Icon(Icons.location_on_outlined),
    const SizedBox(width: 6),
    Expanded(
    child: Text(
    '${business.country} · '
    '${business.region} · '
    '${business.city}',
    style: const TextStyle(fontSize: 16),
    ),
    ),
    ],
    ),

    if (business.address.isNotEmpty) ...[
    const SizedBox(height: 8),
    Text(
    business.address,
    style: const TextStyle(fontSize: 16),
    ),
    ],

    const SizedBox(height: 20),

    const Text(
    'Services',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    Wrap(
    spacing: 8,
    runSpacing: 8,
    children: business.services.map((service) {
    return Chip(
    label: Text(service),
    );
    }).toList(),
    ),

    if (business.availability.isNotEmpty) ...[
    const SizedBox(height: 20),

    const Text(
    'Availability',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    Row(
    children: [
    Icon(
    business.availability == 'Remote'
    ? Icons.public
        : Icons.location_on,
    ),
    const SizedBox(width: 6),
    Expanded(
    child: Text(
    business.availability,
    style: const TextStyle(fontSize: 16),
    ),
    ),
    ],
    ),
    ],

    if (business.languages.isNotEmpty) ...[
    const SizedBox(height: 20),

    const Text(
    'Languages',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    Text(
    business.languages,
    style: const TextStyle(fontSize: 16),
    ),
    ],

    if (business.departments.isNotEmpty) ...[
    const SizedBox(height: 20),

    const Text(
    'Departments',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    Text(
    business.departments,
    style: const TextStyle(fontSize: 16),
    ),
    ],

    if (business.aboutUs.isNotEmpty) ...[
    const SizedBox(height: 20),

    const Text(
    'About Us',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    Text(
    business.aboutUs,
    style: const TextStyle(fontSize: 16),
    ),
    ],
      if (business.otherDetails.isNotEmpty) ...[
        const SizedBox(height: 20),

        const Text(
          'Other Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          business.otherDetails,
          style: const TextStyle(fontSize: 16),
        ),
      ],
    if (business.website.isNotEmpty) ...[
    const SizedBox(height: 20),

    const Text(
    'Website',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),

    const SizedBox(height: 8),

    InkWell(
    onTap: () async {
    final website = business.website.trim();

    final uri = Uri.tryParse(
    website.startsWith('http://') ||
    website.startsWith('https://')
    ? website
        : 'https://$website',
    );

    if (uri != null && uri.hasAuthority) {
    await launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
    );
    }
    },
    child: Text(
    business.website,
    style: const TextStyle(
    fontSize: 16,
    color: Colors.blue,
    decoration: TextDecoration.underline,
    ),
    ),
    ),
    ],

      if (business.socialMedia.values.any(
            (link) => link.trim().isNotEmpty,
      ) ||
          business.additionalSocialMedia.any(
                (item) =>
            (item['platform'] ?? '').trim().isNotEmpty &&
                (item['link'] ?? '').trim().isNotEmpty,
          )) ...[
        const SizedBox(height: 20),

        const Text(
          'Social Media',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        ...business.socialMedia.entries
            .where((entry) => entry.value.trim().isNotEmpty)
            .map(
              (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  entry.value.trim(),
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ),
        ),

        ...business.additionalSocialMedia
            .where(
              (item) =>
          (item['platform'] ?? '').trim().isNotEmpty &&
              (item['link'] ?? '').trim().isNotEmpty,
        )
            .map(
              (item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['platform']!.trim(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  item['link']!.trim(),
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],

      const SizedBox(height: 24),

      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _contactBusiness,
          icon: const Icon(Icons.phone),
          label: const Text('Contact Business'),
        ),
      ),
    ],
    ),
        ),
    );
  }
}

class ProfessionalProfileScreen extends StatefulWidget {
  final Professional professional;

  const ProfessionalProfileScreen({
    super.key,
    required this.professional,
  });

  @override
  State<ProfessionalProfileScreen> createState() =>
      _ProfessionalProfileScreenState();
}

class _ProfessionalProfileScreenState
    extends State<ProfessionalProfileScreen> {
  bool isFavourite = false;
  @override
  void initState() {
    super.initState();
    _loadFavourite();
  }

  Future<void> _loadFavourite() async {
    final prefs = await SharedPreferences.getInstance();
    final favourites =
        prefs.getStringList('favourite_professional_ids') ?? [];

    if (!mounted) return;

    setState(() {
      isFavourite =
          favourites.contains(widget.professional.id);
    });
  }


  Future<void> _toggleFavourite() async {
    final prefs = await SharedPreferences.getInstance();
    final favourites =
        prefs.getStringList('favourite_professional_ids') ?? [];

    if (isFavourite) {
      favourites.remove(widget.professional.id);
    } else if (!favourites.contains(widget.professional.id)) {
      favourites.add(widget.professional.id);
    }

    await prefs.setStringList(
      'favourite_professional_ids',
      favourites,
    );

    if (!mounted) return;

    setState(() {
      isFavourite = !isFavourite;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isFavourite
              ? 'Professional added to favourites.'
              : 'Professional removed from favourites.',
        ),
      ),
    );
  }



  void _contactProfessional() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.phone),
                title: const Text('Call Professional'),
                onTap: () async {
                  Navigator.pop(context);

                  final Uri phoneUri = Uri(
                    scheme: 'tel',
                    path: widget.professional.phone,
                  );

                  try {
                    await launchUrl(phoneUri);
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Unable to open the phone dialer.',
                        ),
                      ),
                    );
                  }
                },
              ),

              ListTile(
                leading: const Icon(Icons.chat, color: Colors.green),
                title: const Text('WhatsApp'),
                onTap: () async {
                  Navigator.pop(context);

                  final whatsappNumber = widget.professional.whatsApp
                      .replaceAll(RegExp(r'[^0-9]'), '');

                  if (whatsappNumber.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('WhatsApp number is not available.'),
                      ),
                    );
                    return;
                  }

                  final Uri whatsappUri = Uri.parse(
                    'https://wa.me/$whatsappNumber',
                  );

                  try {
                    await launchUrl(
                      whatsappUri,
                      mode: LaunchMode.externalApplication,
                    );
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Unable to open WhatsApp.'),
                      ),
                    );
                  }
                },
              ),

              ListTile(
leading: const Icon(Icons.email),
title: const Text('Send Email'),
onTap: () async {
Navigator.pop(context);

final Uri emailUri = Uri(
scheme: 'mailto',
path: widget.professional.email,
);

try {
await launchUrl(emailUri);
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'Unable to open the email app.',
),
),
);
}
},
),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openSocialMediaLink(String link) async {
    final trimmedLink = link.trim();

    if (trimmedLink.isEmpty) return;

    final url = Uri.tryParse(
      trimmedLink.contains('://')
          ? trimmedLink
          : 'https://$trimmedLink',
    );

    if (url == null ||
        (url.scheme != 'https' && url.scheme != 'http')) {
      return;
    }

    await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final professional = widget.professional;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Professional Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const CircleAvatar(
            radius: 45,
            child: Icon(
              Icons.person,
              size: 50,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            professional.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            professional.profession,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
            ),
          ),

          const SizedBox(height: 20),

          // Favourite button
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _toggleFavourite,
              icon: Icon(
                isFavourite
                    ? Icons.favorite
                    : Icons.favorite_border,
              ),
              label: Text(
                isFavourite
                    ? 'Favourited'
                    : 'Add to Favourites',
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Contact button
          SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _contactProfessional,
              icon: const Icon(Icons.contact_phone),
              label: const Text(
                'Contact Professional',
                style: TextStyle(
                  fontSize: 16,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Location',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              const Icon(Icons.location_on_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${professional.country} · '
                      '${professional.region} · '
                      '${professional.city}',
                  style: const TextStyle(
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          const Text(
            'Skills',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: professional.skills
                .map(
                  (skill) => Chip(
                label: Text(skill),
              ),
            )
                .toList(),
          ),

          const SizedBox(height: 24),

          const Text(
            'Services',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: professional.services
                .map(
                  (service) => Chip(
                label: Text(service),
              ),
            )
                .toList(),
          ),

          const SizedBox(height: 24),

          if (professional.availability == 'Remote') ...[
            const Text(
              'Availability',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Row(
              children: [
                Icon(Icons.public),
                SizedBox(width: 8),
                Text(
                  'Available for remote work',
                  style: TextStyle(
                    fontSize: 16,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
          ],


          if (professional.positions.isNotEmpty) ...[
            const Text(
              'Positions Held',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...professional.positions.map(
                  (position) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• $position',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],

          if (professional.yearsOfExperience.isNotEmpty) ...[
            const Text(
              'Years of Experience',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              professional.yearsOfExperience,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
          ],

          if (professional.aboutMe.isNotEmpty) ...[
            const Text(
              'About',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              professional.aboutMe,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
          ],

          if (professional.education.isNotEmpty) ...[
            const Text(
              'Education & Qualifications',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              professional.education,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
          ],

          if (professional.certifications.isNotEmpty) ...[
            const Text(
              'Certifications',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              professional.certifications,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
          ],

          if (professional.website.isNotEmpty) ...[
            const Text(
              'Website',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () async {
                final website = professional.website.trim();
                final uri = Uri.tryParse(
                  website.startsWith('http://') ||
                      website.startsWith('https://')
                      ? website
                      : 'https://$website',
                );

                if (uri != null && uri.hasAuthority) {
                  await launchUrl(
                    uri,
                    mode: LaunchMode.externalApplication,
                  );
                }
              },
              child: Text(
                professional.website,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.blue,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],


          if (professional.socialMedia.values.any(
                (link) => link.trim().isNotEmpty,
          ) ||
              professional.additionalSocialMedia.any(
                    (item) =>
                (item['platform'] ?? '').trim().isNotEmpty &&
                    (item['link'] ?? '').trim().isNotEmpty,
              )) ...[
            const Text(
              'Social Media',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            ...professional.socialMedia.entries
                .where((entry) => entry.value.trim().isNotEmpty)
                .map(
                  (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: () => _openSocialMediaLink(entry.value),
                      child: Text(
                        entry.value.trim(),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Colors.blue,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            ...professional.additionalSocialMedia
                .where(
                  (item) =>
              (item['platform'] ?? '').trim().isNotEmpty &&
                  (item['link'] ?? '').trim().isNotEmpty,
            )
                .map(
                  (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['platform']!.trim(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),

                    GestureDetector(
                      onTap: () => _openSocialMediaLink(item['link']!),
                      child: Text(
                        item['link']!.trim(),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Colors.blue,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],


          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
  TextEditingController();

  bool _obscurePassword = true;
  String _accountType = 'professional';

  bool _isLoading = false;

  Future<void> _createAccount() async {
    final email = _emailController.text.trim();
    final fullName = _fullNameController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

if (fullName.isEmpty ||
email.isEmpty ||
password.isEmpty ||
confirmPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your full name, email and password.'),
        ),
      );
      return;
    }
    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match.'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'email': user.email,
          'fullName': fullName,
          'accountType': _accountType,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('notifications')
            .add({
          'title': 'Welcome to WhosWho',
          'message':
          'Welcome to WhosWho! Your account has been created successfully. '
              'Discover professionals, find services, and connect with others.',
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false,
          'type': 'welcome',
        });
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created successfully.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Unable to create account.';

      if (e.code == 'email-already-in-use') {
        message = 'An account already exists with this email.';
      } else if (e.code == 'weak-password') {
        message = 'The password is too weak.';
      } else if (e.code == 'invalid-email') {
        message = 'Please enter a valid email address.';
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _createAccountWithGoogle() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final result = await GoogleAuthService.signIn();
      final user = result.user;

      if (user == null) {
        throw Exception('Google authentication returned no user.');
      }

      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      final existingUser = await userRef.get(
        const GetOptions(source: Source.server),
      );

      if (existingUser.exists) {
        await FirebaseAuth.instance.signOut();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This Google account is already registered. '
                  'Please use Sign In instead.',
            ),
          ),
        );
        return;
      }

      final enteredName = _fullNameController.text.trim();
      final googleName = user.displayName?.trim() ?? '';

      final accountName = enteredName.isNotEmpty
          ? enteredName
          : (_accountType == 'professional' ? googleName : '');

      if (accountName.isEmpty) {
        await FirebaseAuth.instance.signOut();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _accountType == 'business'
                  ? 'Please enter your business name first.'
                  : 'Please enter your full name first.',
            ),
          ),
        );
        return;
      }

      await userRef.set({
        'email': user.email,
        'fullName': accountName,
        'accountType': _accountType,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await userRef.collection('notifications').add({
        'title': 'Welcome to WhosWho',
        'message':
        'Welcome to WhosWho! Your account has been created successfully. '
            'Discover professionals, find services, and connect with others.',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'type': 'welcome',
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created successfully.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      final message =
      e.code == 'account-exists-with-different-credential'
          ? 'An account already exists with this email. '
          'Please use your existing login method.'
          : 'Google registration failed. Please try again.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      debugPrint('Google registration error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to create your account with Google. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create your WhosWho account',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Register as',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _accountType,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.account_circle_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'professional',
                  child: Text('Professional'),
                ),
                DropdownMenuItem(
                  value: 'business',
                  child: Text('Business'),
                ),
              ],
              onChanged: _isLoading
                  ? null
                  : (value) {
                if (value != null) {
                  setState(() {
                    _accountType = value;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _fullNameController,
              keyboardType: TextInputType.name,
              decoration: InputDecoration(
                labelText: _accountType == 'professional'
                    ? 'Full name'
                    : 'Business name',
                prefixIcon: Icon(
                  _accountType == 'professional'
                      ? Icons.person_outline
                      : Icons.business_outlined,
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email address',
                prefixIcon: Icon(Icons.email_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmPasswordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Confirm Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _createAccount,
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : const Text(
                  'Create Account',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),
            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: _isLoading
                  ? null
                  : _createAccountWithGoogle,
              icon: const Text(
                'G',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4285F4),
                ),
              ),
              label: const Text(
                'Continue with Google',
                style: TextStyle(fontSize: 16),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppUpdateGate extends StatefulWidget {
  final Widget child;

  const AppUpdateGate({
    super.key,
    required this.child,
  });

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate> {
  StreamSubscription<InstallStatus>? _updateSubscription;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates() async {
    // Google Play in-app updates are supported on Android only.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    try {
      final info = await InAppUpdate.checkForUpdate();

      if (!mounted) return;

      // Resume an immediate update already started.
      if (info.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress) {
        if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        } else if (info.installStatus == InstallStatus.downloaded) {
          await InAppUpdate.completeFlexibleUpdate();
        }
        return;
      }

      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      // Priority 4 or 5 means a critical update.
      if (info.updatePriority >= 4 && info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }

      // Ordinary updates are offered as optional background downloads.
      if (info.flexibleUpdateAllowed) {
        final shouldUpdate = await showDialog<bool>(
          context: context,
          barrierDismissible: true,
          builder: (dialogContext) => AlertDialog(
            title: const Text('WhosWho update available'),
            content: const Text(
              'A newer version of WhosWho is available. '
                  'Would you like to download it now?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Later'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Update'),
              ),
            ],
          ),
        );

        if (shouldUpdate == true && mounted) {
          _updateSubscription =
              InAppUpdate.installUpdateListener.listen((status) async {
                if (status == InstallStatus.downloaded && mounted) {
                  await showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Update downloaded'),
                      content: const Text(
                        'WhosWho is ready to install the update.',
                      ),
                      actions: [
                        ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(dialogContext);
                            await InAppUpdate.completeFlexibleUpdate();
                          },
                          child: const Text('Restart now'),
                        ),
                      ],
                    ),
                  );
                }
              });

          await InAppUpdate.startFlexibleUpdate();
        }
      } else if (info.immediateUpdateAllowed) {
        // Use immediate flow if flexible updates are unavailable.
        await InAppUpdate.performImmediateUpdate();
      }
    } catch (e) {
      debugPrint('In-app update check failed: $e');
    }
  }

  @override
  void dispose() {
    _updateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasData) {
          return SocialMediaWall(
            onProfessionalTap: (screenContext, professional) {
              Navigator.push(
                screenContext,
                MaterialPageRoute(
                  builder: (_) => ProfessionalProfileScreen(
                    professional: professional,
                  ),
                ),
              );
            },
            onBusinessTap: (screenContext, business) {
              Navigator.push(
                screenContext,
                MaterialPageRoute(
                  builder: (_) => BusinessProfileScreen(
                    business: business,
                  ),
                ),
              );
            },
          );
        }

        return const WelcomePage();
      },
    );
  }
}