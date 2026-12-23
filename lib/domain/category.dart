import 'package:flutter/material.dart';

class CategoryInfo {
  final String name;
  final IconData icon;
  final Color color;
  const CategoryInfo(this.name, this.icon, this.color);
}

const expenseCategories = <CategoryInfo>[
  CategoryInfo('Food', Icons.restaurant, Colors.orange),
  CategoryInfo('Travel', Icons.directions_bus, Colors.blue),
  CategoryInfo('Rent', Icons.home, Colors.brown),
  CategoryInfo('Bills', Icons.receipt_long, Colors.purple),
  CategoryInfo('Shopping', Icons.shopping_bag, Colors.pink),
  CategoryInfo('Health', Icons.medical_services, Colors.red),
  CategoryInfo('Education', Icons.school, Colors.teal),
  CategoryInfo('Entertainment', Icons.movie, Colors.indigo),
  CategoryInfo('Other', Icons.category, Colors.grey),
];

const incomeCategories = <CategoryInfo>[
  CategoryInfo('Salary', Icons.work, Colors.green),
  CategoryInfo('Business', Icons.store, Colors.green),
  CategoryInfo('Freelance', Icons.laptop, Colors.lightGreen),
  CategoryInfo('Other Income', Icons.attach_money, Colors.green),
];

CategoryInfo categoryInfo(String name) =>
    [...expenseCategories, ...incomeCategories].firstWhere(
      (c) => c.name == name,
      orElse: () => CategoryInfo(name, Icons.label, Colors.blueGrey),
    );
