import 'package:flutter/material.dart';
import '../../domain/models/recipe_models.dart';

class MyKitchenScreen extends StatefulWidget {
  final IngredientsCatalog catalog;
  final Set<String> initialPantryIds;
  final Set<String> initialEquipmentIds;
  final void Function(Set<String> pantryIds, Set<String> equipmentIds) onSave;

  const MyKitchenScreen({
    super.key,
    required this.catalog,
    required this.initialPantryIds,
    required this.initialEquipmentIds,
    required this.onSave,
  });

  @override
  State<MyKitchenScreen> createState() => _MyKitchenScreenState();
}

class _MyKitchenScreenState extends State<MyKitchenScreen> {
  late Set<String> _selectedPantry;
  late Set<String> _selectedEquipment;

  @override
  void initState() {
    super.initState();
    _selectedPantry = Set<String>.from(widget.initialPantryIds);
    _selectedEquipment = Set<String>.from(widget.initialEquipmentIds);
  }

  void _handleSave() {
    if (_selectedEquipment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFD97706),
          content: Text('กรุณาเลือกอุปกรณ์อย่างน้อย 1 อย่างเพื่อใช้กรองเมนูครับ'),
        ),
      );
      return;
    }
    widget.onSave(_selectedPantry, _selectedEquipment);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🍳 ตั้งค่าครัวของฉัน (My Kitchen)'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'ติ๊กไว้ครั้งเดียวจบ! เราจะจำอุปกรณ์และเครื่องปรุงติดบ้านของคุณไว้จับคู่เมนูให้ทุกรอบโดยไม่ต้องสแกนซ้ำ',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          const Text(
            '1. อุปกรณ์ทำครัวที่มีในหอพัก/บ้าน',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...widget.catalog.equipmentCatalog.map((eq) {
            final bool isChecked = _selectedEquipment.contains(eq.id);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: isChecked ? const Color(0xFF27272A) : const Color(0xFF1F1F22),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isChecked ? const Color(0xFFF97316) : Colors.white12,
                  width: isChecked ? 2 : 1,
                ),
              ),
              child: CheckboxListTile(
                value: isChecked,
                activeColor: const Color(0xFFF97316),
                title: Text(
                  '${eq.icon}  ${eq.nameTh}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedEquipment.add(eq.id);
                    } else {
                      _selectedEquipment.remove(eq.id);
                    }
                  });
                },
              ),
            );
          }),
          const SizedBox(height: 20),
          const Text(
            '2. เครื่องปรุง & ของติดบ้าน (ไม่ต้องสแกนทุกรอบ)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: widget.catalog.pantryStaples.map((pantry) {
              final bool isSelected = _selectedPantry.contains(pantry.id);
              return FilterChip(
                selected: isSelected,
                selectedColor: const Color(0xFF10B981).withOpacity(0.25),
                checkmarkColor: const Color(0xFF10B981),
                label: Text(
                  pantry.nameTh,
                  style: TextStyle(
                    fontSize: 15,
                    color: isSelected ? Colors.white : Colors.white70,
                  ),
                ),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedPantry.add(pantry.id);
                    } else {
                      _selectedPantry.remove(pantry.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 32),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _handleSave,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text(
                'บันทึกครัวของฉัน',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

