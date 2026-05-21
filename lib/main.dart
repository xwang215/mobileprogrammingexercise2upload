import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';

void main() {
  runApp(const MemoryMatchingApp());
}

class MemoryMatchingApp extends StatelessWidget {
  const MemoryMatchingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '记忆配对挑战',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily: 'Poppins',
      ),
      home: const GameHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class GameHomePage extends StatefulWidget {
  const GameHomePage({super.key});

  @override
  State<GameHomePage> createState() => _GameHomePageState();
}

class _GameHomePageState extends State<GameHomePage> {
  // 游戏配置
  static const int gridSize = 4; // 4x4网格
  static const int totalCards = gridSize * gridSize; // 16张卡片
  static const int pairCount = totalCards ~/ 2; // 8对

  // 游戏状态变量
  late List<MemoryCard> cards;
  int? firstSelectedIndex;
  int? secondSelectedIndex;
  bool isProcessing = false; // 防止快速点击动画中
  int score = 0;
  int moves = 0;
  Timer? _timer;
  int elapsedSeconds = 0;
  bool gameCompleted = false;

  @override
  void initState() {
    super.initState();
    _initializeGame();
  }

  void _initializeGame() {
    // 生成配对图标 (emoji + 简单图标)
    List<String> icons = _generateIcons();
    // 创建卡片列表
    List<MemoryCard> newCards = [];
    for (int i = 0; i < totalCards; i++) {
      newCards.add(MemoryCard(
        id: i,
        icon: icons[i],
        isMatched: false,
        isFlipped: false,
      ));
    }
    // 随机打乱顺序
    newCards.shuffle();
    setState(() {
      cards = newCards;
      firstSelectedIndex = null;
      secondSelectedIndex = null;
      isProcessing = false;
      score = 0;
      moves = 0;
      elapsedSeconds = 0;
      gameCompleted = false;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!gameCompleted && mounted) {
          setState(() {
            elapsedSeconds++;
          });
        }
      });
    });
  }

  List<String> _generateIcons() {
    // 使用Emoji作为卡片内容，8对不同图标
    List<String> baseIcons = [
      '🐶', '🐱', '🐭', '🐹',  // 动物
      '🐰', '🦊', '🐻', '🐼',  // 动物2
    ];
    // 确保有足够的配对
    List<String> iconSet = [];
    for (int i = 0; i < pairCount; i++) {
      iconSet.add(baseIcons[i % baseIcons.length]);
      iconSet.add(baseIcons[i % baseIcons.length]);
    }
    iconSet.shuffle(); // 再次打乱确保随机性
    return iconSet;
  }

  void _resetGame() {
    _timer?.cancel();
    _initializeGame();
    setState(() {});
  }

  void _onCardTapped(int index) {
    // 游戏结束时，或者正在处理动画，或者卡片已经配对/已经翻开时，不能点击
    if (gameCompleted) return;
    if (isProcessing) return;
    if (cards[index].isMatched) return;
    if (firstSelectedIndex == index) return; // 同一张卡片不处理

    // 如果有第二张卡片处于翻开等待匹配状态，且当前点击的是第二张卡片本身？不允许重复点击
    if (secondSelectedIndex != null && secondSelectedIndex == index) return;

    // 增加移动步数
    setState(() {
      moves++;
    });

    // 情况1：还没有翻开任何卡片
    if (firstSelectedIndex == null) {
      setState(() {
        cards[index].isFlipped = true;
        firstSelectedIndex = index;
      });
    }
    // 情况2：已经翻开了一张卡片，且第二张尚未选择
    else if (secondSelectedIndex == null) {
      setState(() {
        cards[index].isFlipped = true;
        secondSelectedIndex = index;
      });
      // 检查匹配
      _checkMatch();
    }
    // 正常情况下不会进入else, 因为匹配检查后会重置first/second并解锁
  }

  void _checkMatch() async {
    if (firstSelectedIndex == null || secondSelectedIndex == null) return;

    int idx1 = firstSelectedIndex!;
    int idx2 = secondSelectedIndex!;

    bool isMatch = cards[idx1].icon == cards[idx2].icon;

    // 锁定界面，防止额外点击
    setState(() {
      isProcessing = true;
    });

    if (isMatch) {
      // 配对成功
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        setState(() {
          cards[idx1].isMatched = true;
          cards[idx2].isMatched = true;
          // 配对成功后卡片保留朝上展示，但为已完成状态，后续不能再点击
          score += 10;
          firstSelectedIndex = null;
          secondSelectedIndex = null;
          isProcessing = false;
        });

        // 检查游戏是否完成
        _checkGameComplete();
      }
    } else {
      // 配对失败，延迟后翻转回去
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        setState(() {
          cards[idx1].isFlipped = false;
          cards[idx2].isFlipped = false;
          firstSelectedIndex = null;
          secondSelectedIndex = null;
          isProcessing = false;
        });
      }
    }
  }

  void _checkGameComplete() {
    bool allMatched = cards.every((card) => card.isMatched);
    if (allMatched && !gameCompleted) {
      setState(() {
        gameCompleted = true;
      });
      _timer?.cancel();
      // 弹出胜利对话框
      _showWinDialog();
    }
  }

  void _showWinDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        int minutes = elapsedSeconds ~/ 60;
        int seconds = elapsedSeconds % 60;
        String timeStr = "${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('🎉 恭喜通关！ 🎉', textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emoji_events, size: 60, color: Colors.amber),
              const SizedBox(height: 16),
              Text('得分: $score', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              Text('步数: $moves', style: const TextStyle(fontSize: 18)),
              Text('用时: $timeStr', style: const TextStyle(fontSize: 18)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _resetGame();
              },
              child: const Text('再玩一局', style: TextStyle(fontSize: 16)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                // 退出应用提示或直接重置，但退出不是好体验，重置吧
                _resetGame();
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
              child: const Text('新游戏', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('记忆配对挑战', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 2,
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _resetGame();
            },
            tooltip: '重置游戏',
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue.shade50, Colors.blue.shade100],
          ),
        ),
        child: Column(
          children: [
            // 计分牌
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(color: Colors.grey.shade300, blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildInfoChip(Icons.star, '得分', score.toString()),
                  _buildInfoChip(Icons.touch_app, '步数', moves.toString()),
                  _buildInfoChip(Icons.timer, '时间', _formatTime(elapsedSeconds)),
                ],
              ),
            ),
            // 游戏网格
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridSize,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: totalCards,
                  itemBuilder: (context, index) {
                    return MemoryCardWidget(
                      card: cards[index],
                      onTap: () => _onCardTapped(index),
                      isDisabled: gameCompleted || isProcessing,
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!gameCompleted)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: ElevatedButton.icon(
                  onPressed: _resetGame,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('重新开始'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.blue.shade700,
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    elevation: 2,
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.blue.shade700),
          const SizedBox(width: 6),
          Text('$label: ', style: TextStyle(fontSize: 14, color: Colors.grey.shade700)),
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  String _formatTime(int seconds) {
    int mins = seconds ~/ 60;
    int secs = seconds % 60;
    return "${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
  }
}

// 卡片数据模型
class MemoryCard {
  final int id;
  final String icon;
  bool isMatched;
  bool isFlipped;

  MemoryCard({
    required this.id,
    required this.icon,
    required this.isMatched,
    required this.isFlipped,
  });
}

// 卡片UI组件
class MemoryCardWidget extends StatelessWidget {
  final MemoryCard card;
  final VoidCallback onTap;
  final bool isDisabled;

  const MemoryCardWidget({
    super.key,
    required this.card,
    required this.onTap,
    required this.isDisabled,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: (isDisabled || card.isMatched) ? null : onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, animation) {
          return ScaleTransition(scale: animation, child: child);
        },
        child: card.isFlipped || card.isMatched
            ? _buildFrontFace()
            : _buildBackFace(),
      ),
    );
  }

  Widget _buildFrontFace() {
    return Container(
      key: const ValueKey('front'),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFF5F5FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade300, width: 2),
        boxShadow: [
          BoxShadow(color: Colors.grey.shade200, blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Center(
        child: Text(
          card.icon,
          style: const TextStyle(fontSize: 42),
        ),
      ),
    );
  }

  Widget _buildBackFace() {
    return Container(
      key: const ValueKey('back'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade600, Colors.blue.shade800],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.grey.shade400, blurRadius: 4, offset: const Offset(0, 3)),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.question_mark,
          size: 36,
          color: Colors.white.withOpacity(0.9),
        ),
      ),
    );
  }
}