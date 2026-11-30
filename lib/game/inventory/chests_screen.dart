import 'package:flutter/material.dart';

import 'equipment.dart';
import 'equipment_screen.dart' show inventoryResultAr;
import 'inventory.dart';
import 'inventory_controller.dart';

class ChestsScreen extends StatefulWidget {
  const ChestsScreen({super.key, InventoryController? controller})
    : _controller = controller;
  final InventoryController? _controller;
  @override
  State<ChestsScreen> createState() => _ChestsScreenState();
}

class _ChestsScreenState extends State<ChestsScreen> {
  InventoryController get _c =>
      widget._controller ?? InventoryController.instance;
  @override
  void initState() {
    super.initState();
    _c.addListener(_refresh);
    _c.load();
  }

  @override
  void dispose() {
    _c.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _buy(ChestType chest) async {
    final (result, reward) = await _c.mutate((inv) => inv.buyChest(chest));
    if (!mounted) return;
    if (result != InventoryResult.ok || reward == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(inventoryResultAr(result))));
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('فتحت ' + chest.nameAr),
          content: ChestRewardList(reward: reward),
          actions: [
            TextButton(
              key: const ValueKey('chest-reward-ok'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('رائع'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inv = _c.inventoryOrNull;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF101A18),
        appBar: AppBar(
          backgroundColor: const Color(0xFF172720),
          foregroundColor: Colors.white,
          title: const Text('الحقيبة والصناديق'),
        ),
        body: inv == null
            ? const Center(child: CircularProgressIndicator())
            : DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF203A30), Color(0xFF101A18)],
                  ),
                ),
                child: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF344A35), Color(0xFF1A2B25)],
                          ),
                          border: Border.all(
                            color: const Color(
                              0xFFFFD477,
                            ).withValues(alpha: .35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.inventory_2_rounded,
                              color: Color(0xFFFFD477),
                              size: 42,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'خزنة المغامِر',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    'معدات وأسلحة ومواد تطوير — بدون إعلانات أو مشتريات حقيقية',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _coinBalance(inv.coins),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        'اختر صندوقاً',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'العنصر المكرر يتحول تلقائياً إلى مواد تطوير.',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      for (final chest in ChestType.values)
                        Card(
                          color: const Color(0xDD1B2A25),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: Rarity.values[chest.index + 1].color
                                  .withValues(alpha: .35),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(11),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Rarity.values[chest.index + 1].color
                                        .withValues(alpha: .13),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    Icons.inventory_2,
                                    color: Rarity.values[chest.index + 1].color,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        chest.nameAr,
                                        style: TextStyle(
                                          color: Rarity
                                              .values[chest.index + 1]
                                              .color,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        chest.itemCount.toString() +
                                            ' عنصر · ' +
                                            _odds(chest),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  key: ValueKey('buy-' + chest.name),
                                  onPressed: inv.coins >= chest.price
                                      ? () => _buy(chest)
                                      : null,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFD477),
                                    foregroundColor: const Color(0xFF241A08),
                                  ),
                                  child: Text('🪙 ' + chest.price.toString()),
                                ),
                              ],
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

  Widget _coinBalance(int coins) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      '🪙 ' + coins.toString(),
      style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
    ),
  );

  static String _odds(ChestType chest) {
    final weights = chest.rarityWeights;
    final total = weights.reduce((a, b) => a + b);
    return [
      for (var i = 0; i < weights.length; i++)
        if (weights[i] > 0)
          Rarity.values[i].nameAr +
              ' ' +
              (weights[i] * 100 / total).round().toString() +
              '٪',
    ].join('، ');
  }
}

class ChestRewardList extends StatelessWidget {
  const ChestRewardList({super.key, required this.reward});
  final ChestReward reward;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final item in reward.items)
        Text(
          '• ' +
              item.template.nameAr +
              ' (' +
              item.slot.nameAr +
              ') · ' +
              item.rarity.nameAr,
          style: TextStyle(color: item.rarity.color),
        ),
      for (final e in reward.convertedDuplicates.entries)
        Text(
          '• مكرر ← +' + e.value.toString() + ' ' + e.key.nameAr,
          style: const TextStyle(color: Colors.white70),
        ),
    ],
  );
}
