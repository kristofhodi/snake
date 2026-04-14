import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Landscape mode kényszerítése
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const SnakeApp());
}

// ═══════════════════════════════════════════
// APP BELÉPÉSI PONT
// ═══════════════════════════════════════════
class SnakeApp extends StatelessWidget {
  const SnakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Snake',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0A0F),
      ),
      home: const SnakeGameScreen(),
    );
  }
}

// ═══════════════════════════════════════════
// IRÁNYOK ENUM
// ═══════════════════════════════════════════
enum Direction { up, down, left, right }

extension DirectionExtension on Direction {
  /// Megakadályozza, hogy a kígyó 180 fokot forduljon
  bool isOpposite(Direction other) {
    return (this == Direction.up && other == Direction.down) ||
        (this == Direction.down && other == Direction.up) ||
        (this == Direction.left && other == Direction.right) ||
        (this == Direction.right && other == Direction.left);
  }
}

// ═══════════════════════════════════════════
// JÁTÉK ÁLLAPOTA ENUM
// ═══════════════════════════════════════════
enum GameState { idle, playing, paused, gameOver }

// ═══════════════════════════════════════════
// FŐ JÁTÉK KÉPERNYŐ (StatefulWidget)
// ═══════════════════════════════════════════
class SnakeGameScreen extends StatefulWidget {
  const SnakeGameScreen({super.key});

  @override
  State<SnakeGameScreen> createState() => _SnakeGameScreenState();
}

class _SnakeGameScreenState extends State<SnakeGameScreen>
    with TickerProviderStateMixin {
  // ─── Pálya konfiguráció ───────────────────
  static const int kGridColumns = 20;
  static const int kGridRows = 28;
  static const Duration kInitialSpeed = Duration(milliseconds: 200);
  static const Duration kMinSpeed = Duration(milliseconds: 80);

  // ─── Játék állapot változók ───────────────
  List<Point<int>> _snake = []; // A kígyó teste (fejjel az elején)
  Point<int> _food = const Point(0, 0); // Étel pozíciója
  Direction _direction = Direction.right; // Jelenlegi irány
  Direction _nextDirection = Direction.right; // Következő lépés iránya
  GameState _gameState = GameState.idle;
  int _score = 0;
  int _highScore = 0;

  // ─── Időzítő és animáció ──────────────────
  Timer? _gameTimer;
  Duration _currentSpeed = kInitialSpeed;
  final Random _random = Random();

  // ─── Animáció kontrollerek ────────────────
  late AnimationController _foodPulseController;
  late Animation<double> _foodPulseAnimation;
  late AnimationController _gameOverController;
  late Animation<double> _gameOverAnimation;

  // ─── Swipe detekció ───────────────────────
  Offset? _swipeStart;

  @override
  void initState() {
    super.initState();

    // Étel pulzáló animáció
    _foodPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _foodPulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _foodPulseController, curve: Curves.easeInOut),
    );

    // Game Over animáció
    _gameOverController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _gameOverAnimation = CurvedAnimation(
      parent: _gameOverController,
      curve: Curves.elasticOut,
    );

    _initGame();
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _foodPulseController.dispose();
    _gameOverController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════
  // JÁTÉK INICIALIZÁLÁS
  // ═══════════════════════════════════════════
  void _initGame() {
    _gameTimer?.cancel();

    // Kígyó kezdeti pozíciója (középtájon, 3 szegmens)
    final startCol = kGridColumns ~/ 2;
    final startRow = kGridRows ~/ 2;
    _snake = [
      Point(startCol, startRow),
      Point(startCol - 1, startRow),
      Point(startCol - 2, startRow),
    ];

    _direction = Direction.right;
    _nextDirection = Direction.right;
    _score = 0;
    _currentSpeed = kInitialSpeed;
    _gameState = GameState.idle;

    _spawnFood();
    setState(() {});
  }

  // ═══════════════════════════════════════════
  // JÁTÉK INDÍTÁS
  // ═══════════════════════════════════════════
  void _startGame() {
    _gameState = GameState.playing;
    _startTimer();
    setState(() {});
  }

  void _startTimer() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(_currentSpeed, (_) => _gameStep());
  }

  // ═══════════════════════════════════════════
  // EGY JÁTÉKLÉPÉS (game loop)
  // ═══════════════════════════════════════════
  void _gameStep() {
    if (_gameState != GameState.playing) return;

    setState(() {
      // Irány frissítése (buffered input)
      _direction = _nextDirection;

      // Új fej pozíció kiszámítása
      final head = _snake.first;
      Point<int> newHead;

      switch (_direction) {
        case Direction.up:
          newHead = Point(head.x, head.y - 1);
          break;
        case Direction.down:
          newHead = Point(head.x, head.y + 1);
          break;
        case Direction.left:
          newHead = Point(head.x - 1, head.y);
          break;
        case Direction.right:
          newHead = Point(head.x + 1, head.y);
          break;
      }

      // Ütközés vizsgálat – fallal
      if (newHead.x < 0 ||
          newHead.x >= kGridColumns ||
          newHead.y < 0 ||
          newHead.y >= kGridRows) {
        _triggerGameOver();
        return;
      }

      // Ütközés vizsgálat – saját testtel
      if (_snake.contains(newHead)) {
        _triggerGameOver();
        return;
      }

      // Kígyó mozgatása – új fej hozzáadása
      _snake.insert(0, newHead);

      // Étel megevése
      if (newHead == _food) {
        _score += 10;
        if (_score > _highScore) _highScore = _score;
        _spawnFood();
        _increaseDifficulty();
      } else {
        // Ha nem evett, a farok eltávolítása
        _snake.removeLast();
      }
    });
  }

  // ═══════════════════════════════════════════
  // GAME OVER KIVÁLTÁSA
  // ═══════════════════════════════════════════
  void _triggerGameOver() {
    _gameTimer?.cancel();
    _gameState = GameState.gameOver;
    _gameOverController.forward(from: 0);
  }

  // ═══════════════════════════════════════════
  // NEHÉZSÉG NÖVELÉSE
  // ═══════════════════════════════════════════
  void _increaseDifficulty() {
    // Minden 50 pont után gyorsítás
    if (_score % 50 == 0) {
      final newMs = (_currentSpeed.inMilliseconds - 15)
          .clamp(kMinSpeed.inMilliseconds, kInitialSpeed.inMilliseconds);
      _currentSpeed = Duration(milliseconds: newMs);
      _startTimer(); // Timer újraindítása új sebességgel
    }
  }

  // ═══════════════════════════════════════════
  // ÉTEL VÉLETLENSZERŰ MEGJELENÍTÉSE
  // ═══════════════════════════════════════════
  void _spawnFood() {
    Point<int> newFood;
    do {
      newFood = Point(
        _random.nextInt(kGridColumns),
        _random.nextInt(kGridRows),
      );
    } while (_snake.contains(newFood)); // Ne legyen a kígyón
    _food = newFood;
  }

  // ═══════════════════════════════════════════
  // IRÁNYVÁLTÁS (bemenet kezelés)
  // ═══════════════════════════════════════════
  void _changeDirection(Direction newDir) {
    if (_gameState != GameState.playing) return;
    // Ellentétes irányba nem fordulhat
    if (!_direction.isOpposite(newDir)) {
      _nextDirection = newDir;
    }
  }

  // ═══════════════════════════════════════════
  // SWIPE GESZTUS KEZELÉS
  // ═══════════════════════════════════════════
  void _onPanStart(DragStartDetails details) {
    _swipeStart = details.globalPosition;
  }

  void _onPanEnd(DragEndDetails details) {
    if (_swipeStart == null) return;
    if (_gameState == GameState.idle) {
      _startGame();
      return;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_swipeStart == null) return;
    final delta = details.globalPosition - _swipeStart!;

    // Minimális swipe távolság
    if (delta.distance < 20) return;

    if (delta.dx.abs() > delta.dy.abs()) {
      // Vízszintes swipe
      _changeDirection(delta.dx > 0 ? Direction.right : Direction.left);
    } else {
      // Függőleges swipe
      _changeDirection(delta.dy > 0 ? Direction.down : Direction.up);
    }

    _swipeStart = details.globalPosition; // Reset for continuous swipe
  }

  // ═══════════════════════════════════════════
  // UI ÉPÍTÉS
  // ═══════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildGameArea()),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  // ─── Fejléc (pontszám) ────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFF1A1A2E), width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildScoreBox('PONT', _score),
          // Logo
          Column(
            children: [
              Text(
                'SNAKE',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 8,
                  color: const Color(0xFF00FF88),
                  shadows: [
                    Shadow(
                      color: const Color(0xFF00FF88).withOpacity(0.8),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ],
          ),
          _buildScoreBox('LEGJOBB', _highScore),
        ],
      ),
    );
  }

  Widget _buildScoreBox(String label, int value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            letterSpacing: 2,
            color: Color(0xFF555577),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value.toString().padLeft(5, '0'),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE0E0FF),
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  // ─── Játéktér ─────────────────────────────
  Widget _buildGameArea() {
    return GestureDetector(
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      onTap: () {
        if (_gameState == GameState.idle) _startGame();
      },
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF080810),
          border: Border.all(
            color: const Color(0xFF00FF88).withOpacity(0.3),
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00FF88).withOpacity(0.05),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Stack(
            children: [
              // Rács háttér
              _buildGrid(),
              // Játék elemek
              LayoutBuilder(
                builder: (context, constraints) {
                  final cellW = constraints.maxWidth / kGridColumns;
                  final cellH = constraints.maxHeight / kGridRows;
                  return Stack(
                    children: [
                      // Étel
                      _buildFoodWidget(cellW, cellH),
                      // Kígyó
                      ..._buildSnakeWidgets(cellW, cellH),
                    ],
                  );
                },
              ),
              // Overlay képernyők
              if (_gameState == GameState.idle) _buildIdleOverlay(),
              if (_gameState == GameState.gameOver) _buildGameOverOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Rács rajzolás ────────────────────────
  Widget _buildGrid() {
    return CustomPaint(
      painter: GridPainter(
        columns: kGridColumns,
        rows: kGridRows,
        color: const Color(0xFF0F0F1A),
      ),
      child: const SizedBox.expand(),
    );
  }

  // ─── Étel widget ──────────────────────────
  Widget _buildFoodWidget(double cellW, double cellH) {
    // Az AnimatedBuilder egy SizedBox.expand-ba van csomagolva,
    // hogy a Stack kitöltse és a Positioned belül helyesen működjön.
    return SizedBox.expand(
      child: AnimatedBuilder(
        animation: _foodPulseAnimation,
        builder: (context, child) {
          final scale = _foodPulseAnimation.value;
          final size = cellW * 0.7 * scale;
          // Középre igazítás a cellán belül
          final left = _food.x * cellW + (cellW - size) / 2;
          final top = _food.y * cellH + (cellH - size) / 2;
          return Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: size,
                height: size,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF4466),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF4466).withOpacity(0.8),
                        blurRadius: 8 * scale,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── Kígyó szegmensek ────────────────────
  List<Widget> _buildSnakeWidgets(double cellW, double cellH) {
    final List<Widget> widgets = [];
    final total = _snake.length;

    for (int i = 0; i < total; i++) {
      final seg = _snake[i];
      final isHead = i == 0;
      final progress = 1.0 - (i / total) * 0.5; // Fokozatos halványítás
      final padding = isHead ? 1.0 : 2.0;

      // Szín: fej élénkebb, test fokozatosan sötétebb
      final color = isHead
          ? const Color(0xFF00FF88)
          : Color.lerp(
              const Color(0xFF00FF88),
              const Color(0xFF004433),
              (i / total) * 0.7,
            )!;

      widgets.add(
        Positioned(
          left: seg.x * cellW + padding,
          top: seg.y * cellH + padding,
          width: cellW - padding * 2,
          height: cellH - padding * 2,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(isHead ? 4 : 3),
              boxShadow: isHead
                  ? [
                      BoxShadow(
                        color: const Color(0xFF00FF88).withOpacity(0.6),
                        blurRadius: 6,
                        spreadRadius: 0,
                      ),
                    ]
                  : null,
            ),
            // Fej esetén szemek rajzolása
            child: isHead ? _buildSnakeEyes(cellW, cellH) : null,
          ),
        ),
      );
    }
    return widgets;
  }

  // ─── Kígyó szemek ─────────────────────────
  Widget _buildSnakeEyes(double cellW, double cellH) {
    // Szemek pozíciója az irány alapján
    Alignment eye1, eye2;
    switch (_direction) {
      case Direction.right:
        eye1 = const Alignment(0.5, -0.3);
        eye2 = const Alignment(0.5, 0.3);
        break;
      case Direction.left:
        eye1 = const Alignment(-0.5, -0.3);
        eye2 = const Alignment(-0.5, 0.3);
        break;
      case Direction.up:
        eye1 = const Alignment(-0.3, -0.5);
        eye2 = const Alignment(0.3, -0.5);
        break;
      case Direction.down:
        eye1 = const Alignment(-0.3, 0.5);
        eye2 = const Alignment(0.3, 0.5);
        break;
    }

    return Stack(
      children: [
        Align(
          alignment: eye1,
          child: Container(
            width: cellW * 0.25,
            height: cellH * 0.25,
            decoration: const BoxDecoration(
              color: Color(0xFF0A0A0F),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Align(
          alignment: eye2,
          child: Container(
            width: cellW * 0.25,
            height: cellH * 0.25,
            decoration: const BoxDecoration(
              color: Color(0xFF0A0A0F),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Kezdő overlay ────────────────────────
  Widget _buildIdleOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.75),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              '🐍',
              style: TextStyle(fontSize: 48),
            ),
            const SizedBox(height: 16),
            Text(
              'SNAKE',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 36,
                fontWeight: FontWeight.w900,
                letterSpacing: 12,
                color: const Color(0xFF00FF88),
                shadows: [
                  Shadow(
                    color: const Color(0xFF00FF88).withOpacity(0.9),
                    blurRadius: 20,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _blinkingText('KOPPINTS AZ INDÍTÁSHOZ'),
            const SizedBox(height: 8),
            const Text(
              'vagy swipe-olj a mozgáshoz',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: Color(0xFF555577),
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Game Over overlay ────────────────────
  Widget _buildGameOverOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.85),
      child: Center(
        child: ScaleTransition(
          scale: _gameOverAnimation,
          child: Container(
            margin: const EdgeInsets.all(32),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFF0D0D1A),
              border: Border.all(
                color: const Color(0xFFFF4466).withOpacity(0.6),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF4466).withOpacity(0.2),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'GAME OVER',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                    color: const Color(0xFFFF4466),
                    shadows: [
                      Shadow(
                        color: const Color(0xFFFF4466).withOpacity(0.8),
                        blurRadius: 15,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Pontszám
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0A0F),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: const Color(0xFF1A1A2E),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'PONTSZÁM',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          letterSpacing: 3,
                          color: Color(0xFF555577),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _score.toString().padLeft(5, '0'),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE0E0FF),
                          letterSpacing: 4,
                        ),
                      ),
                      if (_score == _highScore && _score > 0) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD700).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFFFD700).withOpacity(0.4),
                            ),
                          ),
                          child: const Text(
                            '🏆  ÚJ REKORD!',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Color(0xFFFFD700),
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Újrajátszás gomb
                GestureDetector(
                  onTap: () {
                    _gameOverController.reset();
                    _initGame();
                    Future.delayed(const Duration(milliseconds: 100), () {
                      _startGame();
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00FF88).withOpacity(0.1),
                      border: Border.all(
                        color: const Color(0xFF00FF88),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'ÚJRA JÁTSZOM',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4,
                        color: const Color(0xFF00FF88),
                        shadows: [
                          Shadow(
                            color: const Color(0xFF00FF88).withOpacity(0.8),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Irányítógombok ───────────────────────
  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      child: Column(
        children: [
          // Fel gomb
          _buildDPadButton(Direction.up, '▲'),
          const SizedBox(height: 4),
          // Bal / Jobb sor
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildDPadButton(Direction.left, '◄'),
              const SizedBox(width: 40),
              _buildDPadButton(Direction.right, '►'),
            ],
          ),
          const SizedBox(height: 4),
          // Le gomb
          _buildDPadButton(Direction.down, '▼'),
        ],
      ),
    );
  }

  Widget _buildDPadButton(Direction dir, String label) {
    return GestureDetector(
      onTap: () {
        if (_gameState == GameState.idle) {
          _startGame();
        }
        _changeDirection(dir);
      },
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F1A),
          border: Border.all(
            color: const Color(0xFF00FF88).withOpacity(0.25),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 18,
              color: Color(0xFF00FF88),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Villogó szöveg ───────────────────────
  Widget _blinkingText(String text) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.2, end: 1.0),
      duration: const Duration(milliseconds: 900),
      builder: (context, opacity, child) {
        return Opacity(
          opacity: opacity,
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              letterSpacing: 3,
              color: Color(0xFF00FF88),
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      },
      onEnd: () => setState(() {}), // Trigger rebuild for blinking effect
    );
  }
}

// ═══════════════════════════════════════════
// RÁCS RAJZOLÓ (CustomPainter)
// ═══════════════════════════════════════════
class GridPainter extends CustomPainter {
  final int columns;
  final int rows;
  final Color color;

  GridPainter({
    required this.columns,
    required this.rows,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.3;

    final cellW = size.width / columns;
    final cellH = size.height / rows;

    // Függőleges vonalak
    for (int col = 1; col < columns; col++) {
      canvas.drawLine(
        Offset(col * cellW, 0),
        Offset(col * cellW, size.height),
        paint,
      );
    }

    // Vízszintes vonalak
    for (int row = 1; row < rows; row++) {
      canvas.drawLine(
        Offset(0, row * cellH),
        Offset(size.width, row * cellH),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(GridPainter oldDelegate) => false;
}
