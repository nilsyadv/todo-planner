class Category {
  const Category({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final int colorValue;
  final int sortOrder;
}

abstract interface class CategoryRepository {
  Stream<List<Category>> watchCategories();
  Future<String> createCategory(String name, int colorValue);
  Future<void> updateCategory(String id, String name, int colorValue);

  /// How many tasks (finished or not, not deleted) use this category.
  Future<int> countTasks(String id);

  /// Soft deletes the category. Refuses while any task still uses it: throws
  /// [CategoryInUseException]; move or delete those tasks first.
  Future<void> deleteCategory(String id);
}

/// A category cannot be deleted while tasks belong to it.
class CategoryInUseException implements Exception {
  const CategoryInUseException(this.taskCount);

  final int taskCount;

  @override
  String toString() =>
      'This category still has $taskCount '
      '${taskCount == 1 ? 'task' : 'tasks'}.';
}
