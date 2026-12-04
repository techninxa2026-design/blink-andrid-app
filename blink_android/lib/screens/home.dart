import '../widgets/notification_bell.dart';
import '../core/foreground_sync.dart';

import 'dart:async';
import '../core/live_api.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/nav.dart';
import '../core/blink_auth_api.dart';
import '../core/blink_home_api.dart';

import '../widgets/ui.dart';
import '../widgets/blink_motion.dart';
import '../widgets/home_navigation.dart';
import '../widgets/blink_full_drawer.dart';
import '../widgets/compact_home_header.dart';
import '../widgets/checkin_detail.dart';

import 'blink_moment_story_gallery.dart';
import 'blink_real_capture.dart';

// ============================================================
// BLINK MOMENTS CONFIGURATION
// ============================================================

const int _momentPageSize = 40;

// Public Moments: every OTHER user's public Moments.
// My Moments: only the currently authenticated user's Moments.
//
// The API must use the same database as the Blink web application.

List<BlinkMoment> filterMomentsForViewer(
    List<BlinkMoment> moments,
    String userId, {
      required bool mine,
    }) {
  if (userId.trim().isEmpty) {
    return <BlinkMoment>[];
  }

  return moments.where((moment) {
    if (moment.id.trim().isEmpty ||
        moment.senderId.trim().isEmpty) {
      return false;
    }

    if (mine) {
      return moment.senderId == userId;
    }

    return moment.senderId != userId;
  }).toList();
}

// ============================================================
// PAGINATION RESULT
// ============================================================

class _MomentBatch {
  const _MomentBatch({
    required this.items,
    required this.seenIds,
    required this.nextOffset,
    required this.hasMore,
    required this.serverCount,
  });

  final List<BlinkMoment> items;
  final Set<String> seenIds;
  final int nextOffset;
  final bool hasMore;
  final int serverCount;
}

// ============================================================
// HOME SCREEN
// ============================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String,dynamic> _profile = {};
  bool _verifiedProfile = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCachedProfile());
  }

  Future<void> _loadCachedProfile() async {
    try {
      final cached = await BlinkAuthApi.cachedUser();
      if (mounted && !_verifiedProfile && cached != null) {
        setState(() => _profile = cached);
      }
    } catch (_) {}
  }

  void _updateProfile(Map<String,dynamic> profile) {
    if (!mounted) return;
    _verifiedProfile = true;
    setState(() => _profile = profile);
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).pushNamed('/profile');
    if (!mounted) return;
    try {
      final profile = await BlinkAuthApi.currentUser();
      if (profile != null) _updateProfile(profile);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,

      drawer: const BlinkFullDrawer(),

      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        centerTitle: true,
        elevation: 0,

        title: const BlinkLogo(
          fontSize: 33,
        ),

        leading: Builder(
          builder: (scaffoldContext) {
            return IconButton(
              tooltip: 'Open Blink navigation',
              icon: const Icon(
                Icons.menu_rounded,
                color: BlinkColors.orangeDark,
                size: 26,
              ),
              onPressed: () {
                Scaffold.of(scaffoldContext).openDrawer();
              },
            );
          },
        ),

        actions: [
          const BlinkNotificationBell(),
          const BlinkMessageButton(),
          const SizedBox(width: 4),
          IconButton(
            key: const ValueKey('blink-home-profile'),
            tooltip: 'My profile',
            onPressed: _openProfile,
            icon: BlinkHomeAvatar(user: _profile, size: 34),
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: _BlinkMomentsFeed(
        showCheckins: true,
        viewerProfile: _profile,
        onProfileLoaded: _updateProfile,
      ),

      bottomNavigationBar: const BlinkBottomBar(
        active: 'home',
      ),
    );
  }
}

// ============================================================
// SEPARATE MOMENTS SCREEN
// Supports:
// /moments
// /moments/mine
// ============================================================

class MomentsFeedScreen extends StatelessWidget {
  const MomentsFeedScreen({
    super.key,
    this.initialMine = false,
  });

  final bool initialMine;

  @override
  Widget build(BuildContext context) {
    return BlinkScreen(
      title: 'Moments',
      active: 'home',
      logoTitle: false,

      trailing: IconButton(
        tooltip: 'Create Moment',
        icon: const Icon(
          Icons.add_circle_rounded,
          color: BlinkColors.orange,
          size: 27,
        ),
        onPressed: () {
          go(context, '/capture');
        },
      ),

      child: _BlinkMomentsFeed(
        initialMine: initialMine,
      ),
    );
  }
}

// ============================================================
// REUSABLE REAL MOMENTS FEED
// ============================================================

class _BlinkMomentsFeed extends StatefulWidget {
  const _BlinkMomentsFeed({
    this.showCheckins = false,
    this.initialMine = false,
    this.viewerProfile = const {},
    this.onProfileLoaded,
  });

  final Map<String,dynamic> viewerProfile;
  final ValueChanged<Map<String,dynamic>>? onProfileLoaded;
  final bool showCheckins;
  final bool initialMine;

  @override
  State<_BlinkMomentsFeed> createState() =>
      _BlinkMomentsFeedState();
}

class _BlinkMomentsFeedState extends State<_BlinkMomentsFeed>
    with WidgetsBindingObserver, ForegroundSync<_BlinkMomentsFeed> {
  final ScrollController _scroll = ScrollController();

  final Set<String> _seenIds = <String>{};

  List<BlinkMoment> _items = <BlinkMoment>[];

  late bool _mine;

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;

  String _viewerId = '';
  String? _error;

  int _offset = 0;
  int _requestVersion = 0;
  List<dynamic> _checkins = [];
  Map<String,bool> _checkinPresence = {};
  int _checkinGeneration = 0;
  DateTime? _lastPresenceRequest;
  int _serverCount = 0;

  @override
  void initState() {
    super.initState();

    _mine = widget.initialMine;

    WidgetsBinding.instance.addObserver(this);

    _scroll.addListener(_onScroll);

    _refresh();
  }

  @override
  void dispose() {
    ++_requestVersion;

    WidgetsBinding.instance.removeObserver(this);

    _scroll.removeListener(_onScroll);
    _scroll.dispose();

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ModalRoute.of(context)?.isCurrent == true) {
      unawaited(refreshFromServer());
    }
  }

  // ==========================================================
  // INFINITE SCROLL
  // ==========================================================

  void _onScroll() {
    if (!_scroll.hasClients) {
      return;
    }

    if (_scroll.position.extentAfter < 550) {
      _loadMore();
    }
  }

  // ==========================================================
  // SWITCH PUBLIC / MY MOMENTS
  // ==========================================================

  void _changeFeed(int index) {
    final nextMine = index == 1;

    if (_mine == nextMine) {
      return;
    }

    setState(() {
      _mine = nextMine;
      _items = <BlinkMoment>[];
    });

    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }

    _refresh();
  }

  // ==========================================================
  // LOAD CHECK-INS INDEPENDENTLY
  // Never block Moments waiting for Check-Ins.
  // ==========================================================

  Future<void> _loadCheckins(int requestVersion) async {
    final generation = ++_checkinGeneration;
    // Presence is optional and must never delay or block the check-in feed.
    final now = DateTime.now();
    if (_lastPresenceRequest == null ||
        now.difference(_lastPresenceRequest!) >= const Duration(seconds: 25)) {
      _lastPresenceRequest = now;
      unawaited(_loadCheckinPresence());
    }
    try {
      final rows = arr(await LiveApi.call('GET', '/checkins'));
      if (!mounted || requestVersion != _requestVersion ||
          generation != _checkinGeneration) return;
      setState(() => _checkins = rows);
    } catch (error) {
      if (kDebugMode) debugPrint('[Blink Check-Ins] $error');
    }
  }

  Future<void> _loadCheckinPresence() async {
    try {
      final rows = arr(await LiveApi.call('GET', '/inbox/presence'));
      final statuses = <String,bool>{
        for (final row in rows)
          if (field(row,'userId').isNotEmpty)
            field(row,'userId'): obj(row)['online'] == true,
      };
      if (mounted) setState(() => _checkinPresence = statuses);
    } catch (_) {
      if (mounted) setState(() => _checkinPresence = {});
    }
  }

  // ==========================================================
  // GET VISIBLE MOMENTS FROM SERVER
  //
  // Public:
  // GET /moments?skip=0&take=40
  //
  // My:
  // GET /moments/mine?skip=0&take=40
  //
  // The server applies the global feed visibility rule.
  // Flutter also checks senderId for safety.
  // ==========================================================

  Future<_MomentBatch> _fetchBatch({
    required bool mine,
    required String viewerId,
    required int startOffset,
    required Set<String> existingIds,
  }) async {
    final collected = <BlinkMoment>[];
    final seen = Set<String>.from(existingIds);

    int offset = startOffset;
    int returnedTotal = 0;
    bool hasMore = false;

    // Avoid appearing empty if an older server returns
    // a page containing only the logged-in user's posts.
    //
    // At most five pages are scanned per operation.
    // Further pages remain available through Load More.

    for (int scan = 0; scan < 5; scan++) {
      final page = await BlinkHomeApi.moments(
        mine: mine,
        skip: offset,
        take: _momentPageSize,
      );

      returnedTotal += page.length;
      offset += page.length;

      final unseen = <BlinkMoment>[];

      for (final moment in page) {
        if (moment.id.isEmpty) {
          continue;
        }

        if (seen.add(moment.id)) {
          unseen.add(moment);
        }
      }

      final visible = filterMomentsForViewer(
        unseen,
        viewerId,
        mine: mine,
      );

      collected.addAll(visible);

      if (kDebugMode) {
        debugPrint('========== BLINK MOMENTS DEBUG ==========');
        debugPrint('API: ${BlinkHomeApi.baseUrl}');
        debugPrint('Viewer ID: $viewerId');
        debugPrint('Feed: ${mine ? "MY MOMENTS" : "PUBLIC MOMENTS"}');
        debugPrint('Page offset: ${offset - page.length}');
        debugPrint('Server returned: ${page.length}');
        debugPrint('Visible after filter: ${visible.length}');

        for (final moment in page) {
          debugPrint(
            'Moment ID: ${moment.id} '
                '| Owner: ${moment.senderId} '
                '| Type: ${moment.mediaType}',
          );
        }

        debugPrint('=========================================');
      }

      // If the backend repeats an existing page,
      // stop instead of requesting the same data forever.
      hasMore =
          page.length == _momentPageSize && unseen.isNotEmpty;

      if (!hasMore || collected.isNotEmpty) {
        break;
      }
    }

    return _MomentBatch(
      items: collected,
      seenIds: seen,
      nextOffset: offset,
      hasMore: hasMore,
      serverCount: returnedTotal,
    );
  }

  // ==========================================================
  // REFRESH FEED
  // ==========================================================

  bool _syncing = false;

  @override
  Future<void> refreshFromServer() async {
    if (widget.showCheckins) unawaited(_loadCheckins(_requestVersion));
    if (_loading || _loadingMore || _syncing || _viewerId.isEmpty) return;
    _syncing = true;
    final request = _requestVersion;
    final mine = _mine;
    final target = _offset;
    try {
      final items = <BlinkMoment>[];
      var seen = <String>{};
      var offset = 0;
      var count = 0;
      var hasMore = true;
      // Re-read the loaded window, not just merge new rows. Missing records
      // are deletions (or no longer visible), so they must disappear.
      do {
        final batch = await _fetchBatch(
          mine: mine, viewerId: _viewerId, startOffset: offset,
          existingIds: seen,
        );
        items.addAll(batch.items);
        seen = batch.seenIds;
        count += batch.serverCount;
        if (batch.nextOffset == offset) { hasMore = false; break; }
        offset = batch.nextOffset;
        hasMore = batch.hasMore;
      } while (hasMore && offset < target);
      if (!mounted || request != _requestVersion || mine != _mine) return;
      setState(() {
        _items = items;
        _seenIds..clear()..addAll(seen);
        _offset = offset;
        _serverCount = count;
        _hasMore = hasMore;
        _error = null;
      });

    } finally {
      _syncing = false;
    }
  }

  Future<void> _refresh() async {
    final request = ++_requestVersion;
    final mine = _mine;

    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _hasMore = false;

      _items = <BlinkMoment>[];
      _seenIds.clear();

      _offset = 0;
      _serverCount = 0;
    });

    if (widget.showCheckins) {
      unawaited(_loadCheckins(request));
    }

    try {
      // Always verify the active account against NestJS.
      final user = await BlinkAuthApi.currentUser();

      if (!mounted || request != _requestVersion) {
        return;
      }

      if (user == null) {
        go(context, '/login', replace: true);
        return;
      }

      final viewerId = (user['id'] ?? '').toString().trim();

      if (viewerId.isEmpty) {
        throw const BlinkHomeError(
          'Cannot identify the logged-in Blink user.',
        );
      }

      setState(() => _viewerId = viewerId);
      widget.onProfileLoaded?.call(user);

      final result = await _fetchBatch(
        mine: mine,
        viewerId: viewerId,
        startOffset: 0,
        existingIds: <String>{},
      );

      if (!mounted ||
          request != _requestVersion ||
          mine != _mine) {
        return;
      }

      setState(() {
        _viewerId = viewerId;

        _items = result.items;

        _seenIds
          ..clear()
          ..addAll(result.seenIds);

        _offset = result.nextOffset;
        _hasMore = result.hasMore;
        _serverCount = result.serverCount;

        _loading = false;
        _error = null;
      });

      if (kDebugMode) {
        debugPrint(
          '[Blink Feed] Viewer=$viewerId '
              'Mine=$mine '
              'Server=$_serverCount '
              'Visible=${_items.length}',
        );
      }
    } catch (error) {
      if (!mounted || request != _requestVersion) {
        return;
      }

      setState(() {
        _loading = false;
        _error = error.toString();
      });

      if (kDebugMode) {
        debugPrint('[Blink Feed Error] $error');
      }
    }
  }

  // ==========================================================
  // LOAD MORE MOMENTS
  // ==========================================================

  Future<void> _loadMore() async {
    if (!mounted ||
        _loading ||
        _loadingMore ||
        _syncing ||
        !_hasMore ||
        _viewerId.isEmpty) {
      return;
    }

    final request = _requestVersion;
    final mine = _mine;
    final offset = _offset;

    setState(() {
      _loadingMore = true;
    });

    try {
      final result = await _fetchBatch(
        mine: mine,
        viewerId: _viewerId,
        startOffset: offset,
        existingIds: _seenIds,
      );

      if (!mounted ||
          request != _requestVersion ||
          mine != _mine) {
        return;
      }

      setState(() {
        _seenIds
          ..clear()
          ..addAll(result.seenIds);

        _items.addAll(result.items);

        _offset = result.nextOffset;
        _hasMore = result.hasMore;
        _serverCount += result.serverCount;

        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || request != _requestVersion) {
        return;
      }

      setState(() {
        _loadingMore = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load more Moments: $error'),
        ),
      );
    }
  }

  // ==========================================================
  // FEED HEADER
  // ==========================================================

  Widget _buildHeader() {
    return BlinkCompactHomeHeader(
      showCheckins: widget.showCheckins,
      checkins: _checkins,
      viewerId: _viewerId,
      mine: _mine,
      loading: _loading,
      onCreate: () => go(context, '/capture'),
      onReels: () => go(context, '/reels'),
      viewerProfile: widget.viewerProfile,
      presence: _checkinPresence,
      onCreateCheckin: () async {
        await Navigator.of(context).pushNamed('/checkin/create');
        if (mounted) await _loadCheckins(_requestVersion);
      },
      onCheckin: (item) async {
        if (field(item,'userId') == _viewerId) {
          await Navigator.of(context).pushNamed('/checkin/create');
          if (mounted) await _loadCheckins(_requestVersion);
        } else {
          await showBlinkCheckin(context, item, _viewerId);
        }
      },
      onRefresh: _refresh,
      onFeedChanged: _changeFeed,
    );
  }

  // ==========================================================
  // FEED FOOTER / LOADING / EMPTY
  // ==========================================================

  Widget _buildFooter() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(34),
        child: Center(
          child: CircularProgressIndicator(
            color: BlinkColors.orange,
          ),
        ),
      );
    }

    if (_error != null) {
      return _feedState(
        icon: Icons.error_outline_rounded,
        message: _error!,
        action: 'Retry',
        onPressed: _refresh,
      );
    }

    if (_items.isEmpty) {
      return _feedState(
        icon: _mine
            ? Icons.photo_library_outlined
            : Icons.public_rounded,
        message: _mine
            ? 'You have not uploaded any Moments yet.'
            : _hasMore
            ? 'Searching more public Moments from other Blink members.'
            : 'No public Moments from other members were returned by the server.',
        action: _hasMore ? 'Find more Moments' : 'Refresh',
        onPressed: _hasMore ? _loadMore : _refresh,
      );
    }

    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: _loadingMore
              ? const CircularProgressIndicator(
            color: BlinkColors.orange,
          )
              : OutlinedButton.icon(
            onPressed: _loadMore,
            icon: const Icon(Icons.expand_more_rounded),
            label: const Text('Load more Moments'),
          ),
        ),
      );
    }

    return const SizedBox(height: 24);
  }

  Widget _feedState({
    required IconData icon,
    required String message,
    required String action,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 38, 22, 24),
      child: Column(
        children: [
          Icon(
            icon,
            color: BlinkColors.orange,
            size: 45,
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 15),
          FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(action),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // MAIN FEED UI
  //
  // One continuous top-to-bottom scroll. The four-column Moments grid is a
  // lazy SliverGrid (no nested sideways carousel and no nested scroll view).
  // Reels remain a separate vertical PageView in reels.dart.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: BlinkColors.orange,
      onRefresh: _refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          BlinkMomentStoryGrid(
            moments: _items,
            onOpen: (selected) async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => BlinkMomentViewer(
                  moments: List<BlinkMoment>.of(_items),
                  initialIndex: selected,
                  viewerId: _viewerId,
                ),
              ));
              if (mounted) await _refresh();
            },
          ),
          SliverToBoxAdapter(child: _buildFooter()),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }
}

// ============================================================
// EXPLORE SCREEN
// Preserves the existing Blink sections and destinations.
// ============================================================

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    const items = <_ExploreItem>[
      _ExploreItem(
        'Secrets',
        'Guess and reveal',
        Icons.auto_awesome_rounded,
        Color(0xFFFFE9E5),
        '/secrets',
        Color(0xFFED3552),
      ),
      _ExploreItem(
        'Hearts',
        'Express feelings',
        Icons.favorite_rounded,
        Color(0xFFFFE4E9),
        '/hearts',
        Color(0xFFF2466D),
      ),
      _ExploreItem(
        'Check-ins',
        'Create experiences',
        Icons.location_on_rounded,
        Color(0xFFE4F6E7),
        '/checkins',
        Color(0xFF2DA85B),
      ),
      _ExploreItem(
        'IRL Plans',
        'Connect offline',
        Icons.location_city_rounded,
        Color(0xFFE5F1FD),
        '/irl',
        Color(0xFF287BDA),
      ),
      _ExploreItem(
        'Exchange',
        'Explore services',
        Icons.shopping_bag_rounded,
        Color(0xFFFFEDDE),
        '/exchange',
        Color(0xFFEF8D00),
      ),
      _ExploreItem(
        'Business Match',
        'Discover opportunities',
        Icons.business_center_rounded,
        Color(0xFFFFEACD),
        '/business',
        Color(0xFFFF7900),
      ),
      _ExploreItem(
        'Creator Tasks',
        'Participate & earn',
        Icons.task_alt_rounded,
        Color(0xFFF4E6FE),
        '/tasks',
        Color(0xFF964ACC),
      ),
      _ExploreItem('Creator Dashboard', 'Manage your tasks', Icons.dashboard_outlined, Color(0xFFF4E6FE), '/creator', Color(0xFF964ACC)),
      _ExploreItem('My Moments', 'Your published Moments', Icons.photo_library_outlined, Color(0xFFFFE3DB), '/moments/mine', BlinkColors.orange),
      _ExploreItem(
        'BP Rewards',
        'Your Blink Points',
        Icons.stars_rounded,
        Color(0xFFE9F5FF),
        '/wallet',
        Color(0xFF4084DB),
      ),
      _ExploreItem(
        'Moments',
        'Everyday moments',
        Icons.camera_alt_rounded,
        Color(0xFFFFE3DB),
        '/moments',
        BlinkColors.orange,
      ),
      _ExploreItem(
        'Messages',
        'Stay connected',
        Icons.chat_bubble_outline_rounded,
        Color(0xFFE4FAEF),
        '/inbox',
        Color(0xFF26A978),
      ),
    ];

    final visible = items.where((item) =>
      item.name.toLowerCase().contains(_query.toLowerCase()) ||
      item.subtitle.toLowerCase().contains(_query.toLowerCase())).toList();
    return BlinkScreen(
      title: 'Explore',
      active: 'explore',
      logoTitle: false,

      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const BlinkFeatureHero(
            eyebrow:'ONE APP. SO MANY STORIES.',
            title:'Find your next thing.',
            subtitle:'New people, creative challenges, real-life plans and conversations that matter.',
            icon:Icons.explore_rounded,
            mood:BlinkMood.studio,
          ),
          const SectionHeading(
            'Explore Blink',
            subtitle: 'Find all Blink experiences in one place',
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(15, 1, 15, 13),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (text) => setState(() => _query = text.trim()),
              decoration: InputDecoration(
                hintText: 'Find a Blink experience…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                  ? const Icon(Icons.tune_rounded, size: 19)
                  : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close_rounded)),
              ),
            ),
          ),

          if (visible.isEmpty)
            BlinkExperienceState(
              title: 'No matching features',
              subtitle: 'Try searching for people, tasks, chats or places.',
              icon: Icons.travel_explore_rounded,
              action: () { _search.clear(); setState(() => _query = ''); },
              actionLabel: 'See all features',
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 7, 15, 18),
            child: LayoutBuilder(builder: (context, constraints) => GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visible.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                // Fixed aspect ratios truncate cards at large accessibility
                // sizes. Give subtitles enough room instead of overflow.
                mainAxisExtent: 148 +
                  43 * MediaQuery.textScalerOf(context).scale(1.0),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemBuilder: (context, index) {
                final tile = visible[index];

                final dark = index % 4 == 0 || index % 4 == 3;
                final accent = tile.iconColor;
                final topColor = dark
                  ? Color.lerp(accent, const Color(0xFF1A1929), .56)!
                  : Colors.white;
                final bottomColor = dark
                  ? Color.lerp(accent, const Color(0xFF282434), .36)!
                  : Color.lerp(tile.background, Colors.white, .19)!;
                return BlinkReveal(
                  delay: Duration(milliseconds: 40 * (index % 4)),
                  child: BlinkPressable(
                    semanticLabel: 'Open ' + tile.name,
                    onTap: () => go(context, tile.route),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [topColor, bottomColor]),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(26),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(26)),
                        border: Border.all(
                          color: accent.withValues(alpha: dark ? .5 : .19),
                          width: 1.1),
                      ),
                      child: Stack(children: [
                        Positioned(right: -35, top: -30,
                          child: IgnorePointer(child: Container(
                            width: 108, height: 108,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: dark
                                  ? const Color(0x28FFFFFF)
                                  : accent.withValues(alpha: .085),
                                width: 18)),
                          ))),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(13, 13, 12, 13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Container(
                                  width: 49, height: 49,
                                  decoration: BoxDecoration(
                                    color: dark
                                      ? const Color(0x2BFFFFFF)
                                      : accent.withValues(alpha: .11),
                                    border: Border.all(color: dark
                                      ? const Color(0x48FFFFFF)
                                      : accent.withValues(alpha: .18)),
                                    borderRadius: BorderRadius.circular(17)),
                                  child: Icon(tile.icon,
                                    color: dark ? Colors.white : accent,
                                    size: 25),
                                ),
                                const Spacer(),
                                Icon(Icons.north_east_rounded,
                                  color: dark ? Colors.white70 : accent,
                                  size: 17),
                              ]),
                              const Spacer(),
                              Text(tile.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: dark ? Colors.white : BlinkColors.ink,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.25)),
                              const SizedBox(height: 6),
                              Text(tile.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: dark
                                    ? const Color(0xE5FFFFFF)
                                    : BlinkColors.muted,
                                  fontSize: 11.3, height: 1.35)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                );
              },
            )),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// EXPLORE ITEM MODEL
// ============================================================

class _ExploreItem {
  final String name;
  final String subtitle;
  final IconData icon;
  final Color background;
  final String route;
  final Color iconColor;

  const _ExploreItem(
      this.name,
      this.subtitle,
      this.icon,
      this.background,
      this.route,
      this.iconColor,
      );
}

// ============================================================
// CAPTURE SCREEN
// Same real camera/gallery/upload implementation.
// ============================================================

class CaptureScreen extends StatelessWidget {
  const CaptureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const BlinkRealCaptureScreen();
  }
}
