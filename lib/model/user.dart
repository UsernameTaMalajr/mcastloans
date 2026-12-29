class User {
  final String id;
  final String name;

  User.load({
    required this.id,
    required this.name,
  });

  User({
    required this.id,
    required this.name,
  });

  factory User.fromJson(Map<String, dynamic> json) => User.load(
    id: json['loanId'] as String,
    name: json['itemId'] as String,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
  };
}