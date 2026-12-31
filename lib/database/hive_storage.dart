import 'package:hive_flutter/hive_flutter.dart';
import '../model/loan.dart';
import '../model/user.dart';

class HiveStorage {
  final Box box;

  HiveStorage(this.box);

  static Future<HiveStorage> open() async {
    final box = await Hive.openBox('loan_database');
    return HiveStorage(box);
  }

  //read all loans inside the db
  List<Loan> read() {
    final loans = box.get('loans', defaultValue: []);

    return (loans as List).map((entry) {
      return Loan.fromJson(
        Map<String, dynamic>.from(entry),
      );
    }).toList();
  }

  //function which will be used to remove/add when returning/borrowing
  Future<void> write(List<Loan> loans) async {
    await box.put(
      'loans',
      loans.map((loan) => loan.toJson()).toList(),
    );
  }

  //read all the users in the db
  List<User> readUsers() {
    final entries = box.get('users', defaultValue: []);

    return (entries as List).map((entry) {
      return User.fromJson(
        Map<String, dynamic>.from(entry),
      );
    }).toList();
  }

  //update users in the db if the person decides to add more users
  Future<void> writeUsers(List<User> users) async {
    await box.put(
      'users',
      users.map((user) => user.toJson()).toList(),
    );
  }
}