import 'dart:async';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapLibreMapController? _controller;

  bool _isLoading = true;
  bool _hasError = false;
  bool _mapReady = false;
  Timer? _loadingTimeout;
  DateTime? _loadingStartedAt;

  // Bounding box couvrant TOUTE la region de Dakar:
  // Dakar, Goree, Ngor, Yoff, Almadies, Ouakam, Mermoz, Plateau, Medina,
  // Guediawaye, Pikine, Keur Massar, Rufisque, Bargny, Diamniadio,
  // Sebikotane, Sangalkam, Bambilor, Tivaouane Peulh, Jaxaay, Kounoune.
  static const LatLng _dakarSouthWest = LatLng(14.62, -17.56);
  static const LatLng _dakarNorthEast = LatLng(14.84, -17.10);

  // Centre approximatif de la region (fallback avant chargement du style).
  static const LatLng _fallbackCenter = LatLng(14.73, -17.33);
  static const double _fallbackZoom = 10.0;

  // Style
  static const String _styleUrl =
      'https://tiles.openfreemap.org/styles/liberty';

  @override
  void initState() {
    super.initState();
    _loadingStartedAt = DateTime.now();
    _startLoadingTimeout();
  }

  @override
  void dispose() {
    _loadingTimeout?.cancel();
    super.dispose();
  }

  void _startLoadingTimeout() {
    _loadingTimeout?.cancel();
    _loadingTimeout = Timer(const Duration(seconds: 30), () {
      if (!mounted || !_isLoading) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    });
  }

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
  }

  Future<void> _onStyleLoaded() async {
    _loadingTimeout?.cancel();
    if (!mounted) return;

    const minLoadingMs = 800;
    final startedAt = _loadingStartedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(startedAt).inMilliseconds;
    if (elapsed < minLoadingMs) {
      await Future<void>.delayed(
        Duration(milliseconds: minLoadingMs - elapsed),
      );
    }
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _hasError = false;
      _mapReady = true;
    });

    // Attendre que le layout soit finalise avant de cadrer.
    // Cela garantit que le widget a ses dimensions finales sur TOUS
    // les appareils (mobile, tablette, web, emulateur).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fitDakarRegion();
      }
    });
  }

  /// Cadre la carte pour afficher toute la region de Dakar.
  /// Utilise LatLngBounds: le zoom est calcule automatiquement
  /// en fonction de la taille reelle de l'ecran.
  void _fitDakarRegion() {
    if (_controller == null) return;

    final bounds = LatLngBounds(
      southwest: _dakarSouthWest,
      northeast: _dakarNorthEast,
    );

    // moveCamera (pas animateCamera) pour un cadrage immediat et fiable.
    // Le padding de 50px laisse de l'espace sur les bords.
    //
    // NOTE: Si votre version de maplibre_gl n'accepte pas les parametres
    // nommes (left, top, right, bottom), remplacez par:
    //   CameraUpdate.newLatLngBounds(bounds, 50)
    _controller!.moveCamera(
      CameraUpdate.newLatLngBounds(
        bounds,
        left: 50,
        top: 50,
        right: 50,
        bottom: 50,
      ),
    );
  }

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _mapReady = false;
    });
    _loadingStartedAt = DateTime.now();
    _startLoadingTimeout();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MapScreen()),
    );
  }

  void _showComingSoon(String featureName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$featureName: bientot disponible')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Carte plein ecran.
          // Camera initiale neutre (pas de tilt/bearing) - le vrai cadrage
          // se fait dans _onStyleLoaded via _fitDakarRegion().
          MapLibreMap(
            styleString: _styleUrl,
            initialCameraPosition: const CameraPosition(
              target: _fallbackCenter,
              zoom: _fallbackZoom,
              tilt: 0,
              bearing: 0,
            ),
            onMapCreated: _onMapCreated,
            onStyleLoadedCallback: _onStyleLoaded,
            compassEnabled: true,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            rotateGesturesEnabled: true,
            tiltGesturesEnabled: true,
          ),

          // Ecran de chargement (cache la carte en dessous).
          if (_isLoading)
            Container(
              color: Colors.white,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Chargement de la carte...',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),

          // Erreur reseau.
          if (_hasError)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off, size: 50),
                  const SizedBox(height: 12),
                  const Text('Impossible de charger la carte'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _retryLoading,
                    child: const Text('Reessayer'),
                  ),
                ],
              ),
            ),

          // En-tete.
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B4F8A),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Carte Dakar',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_mapReady)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Carte prete',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Boutons d'action.
          SafeArea(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12, bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'recenter',
                      onPressed: _fitDakarRegion,
                      child: const Icon(Icons.my_location),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'bus',
                      onPressed: () =>
                          _showComingSoon('Bus en temps reel'),
                      child: const Icon(Icons.directions_bus),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'stops',
                      onPressed: () => _showComingSoon('Arrets'),
                      child: const Icon(Icons.pin_drop),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'lines',
                      onPressed: () =>
                          _showComingSoon('Traces de lignes'),
                      child: const Icon(Icons.alt_route),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'interactions',
                      onPressed: () =>
                          _showComingSoon('Interactions carte'),
                      child: const Icon(Icons.touch_app),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
