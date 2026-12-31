import 'package:equipment_loan_v1_starter_app/model/loan.dart';
import 'package:equipment_loan_v1_starter_app/model/user.dart';
import 'package:material_ui/material_ui.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'services/notification_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'database/hive_storage.dart';

var equipment = <String, String>{
  'ACM-01': 'Action Camera',
  'TRI-01': 'Travel tripod',
  'MIC-01': 'Shure microphone',
  'LPT-01': 'Dell Laptop',
  'AUD-01': 'Audio recorder',
  'GIM-01': 'Handheld gimbal',
};

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  //initialise Hive db and notifications before the main app
  await Hive.initFlutter();
  await NotificationService.init();

  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  bool darkMode = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MCAST Equipment Loan Administration',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        brightness: Brightness.light,
      ),

      darkTheme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        brightness: Brightness.dark,
      ),

      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,

      home: LoanDesk(
        darkMode: darkMode,
        onThemeChanged: (value) {
          setState(() {
            darkMode = value;
          });
        },
      ),
    );
  }
}

class LoanDesk extends StatefulWidget {
  final bool darkMode;
  final ValueChanged<bool> onThemeChanged;

  const LoanDesk({
    super.key,
    required this.darkMode,
    required this.onThemeChanged,
  });

  @override
  State<LoanDesk> createState() {
    return _LoanDeskState();
  }
}

class _LoanDeskState extends State<LoanDesk> {
  //switch to generate 200 entries for profiling and testing
  var largeCatalogue = true;

  int screen = 0;
  HiveStorage? hiveStorage;
  bool saving = false;
  List<Loan> loans = [];
  List<User> users = [];

  @override
  void initState() {
    super.initState();
    load();

    if (largeCatalogue) {
      equipment.addAll({
        for (var i = 1; i <= 200; i++) 'KIT-$i': 'Media kit $i',
      });
    }
  }

  Future<void> load() async {
    try {
      final storage = await HiveStorage.open();

      final loadedLoans = storage.read(); //read the laons
      final loadedUsers = storage.readUsers(); //read the users

      if (!mounted) return;

      setState(() {
        hiveStorage = storage;
        loans = loadedLoans;
        users = loadedUsers;
      });
    } catch (e) {
      print('Error saving loans: $e');
      if (!mounted) return;
      //setState(() => loadError = 'Could not open saved loans.');
    }
  }

  Future<void> save(List<Loan> updated) async {
    if (hiveStorage == null || saving) return;

    setState(() => saving = true);

    try {
      await hiveStorage!.write(updated); //update the loans in the hive storage 

      if (!mounted) return;

      setState(() {
        loans = updated;
      });

      print('Successfully saved ${loans.length} loans');
    } catch (e) {
      print('Error saving loans: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the change. Try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> borrow(String itemId, String userId, String? photoPath,) async {
    // if (saving || isOnLoan(itemId)) return;
    final borrowedDateTime = DateTime.now();
    final loan = Loan(
      itemId: itemId,
      userId: userId,
      borrowedDateTime: borrowedDateTime,
      dueDateTime: borrowedDateTime.add(const Duration(hours: 48)),
      photoPath: photoPath
    );
    await save([...loans, loan]);

    //schedule the notfications
    if (loans.any((entry) => entry.loanId == loan.loanId)) {
      await NotificationService.scheduleReminder(
        equipment.keys.toList().indexOf(itemId),
        equipment[itemId] ?? itemId,
        loan.dueDateTime,
      );
    }
  }

  void addUser() {
    String name = '';
    int id = 1;

    //getting the highest id in users and incrementing it for a unique id
    for (var user in users) {
      int userId = int.parse(user.id.replaceFirst('STN-', ''));

      if (userId >= id) {
        id = userId + 1;
      }
    }

    String generatedId = 'STN-$id';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add user'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (value) => name = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              if (name.trim().isEmpty || hiveStorage == null) return;

              //add the User to a local array with all the other users
              final updatedUsers = [
                ...users,
                User(id: generatedId, name: name.trim()),
              ];

              //actually write the users in the hive db
              await hiveStorage!.writeUsers(updatedUsers);

              if (!mounted) return;

              //update users state so list can be refreshed
              setState(() {
                users = updatedUsers;
              });

              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void borrowDialog(String itemId) {
    User? selectedUser;
    String? photoPath;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Borrow ${equipment[itemId]}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<User>(
              decoration: const InputDecoration(
                labelText: 'Select user',
              ),
              items: users.map((user) {
                return DropdownMenuItem(
                  value: user,
                  child: Text('${user.name} - ${user.id}'),
                );
              }).toList(),
              onChanged: (value) => selectedUser = value,
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12,30,12,12),
              child: ElevatedButton.icon(
                onPressed: () async {
                  photoPath = await takePhoto();
                },
                icon: const Icon(Icons.camera_alt),
                label: const Text('Take photo'),
              ),
            )    
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              //do not allow the user to be null
              if (selectedUser == null){
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('A user must be selected'),
                  ),
                );

                return;
              } 

              //get how many loans the user has
              int activeLoans = loans.where((loan) => loan.userId == selectedUser!.id).length;

              if (activeLoans >= 2) { //if user has more than 2 loans, return
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('User already has 2 active loans.'),
                  ),
                );
                return;
              }

              borrow(itemId, selectedUser!.id, photoPath);
              Navigator.pop(context);
            },
            child: const Text('Borrow'),
          ),
        ],
      ),
    );
  }

  bool isOnLoan(String itemId) => loans.any((loan) => loan.itemId == itemId);

  Future<void> returnLoan(Loan loan) async {
    if (saving) return;
    await save(loans.where((entry) => entry.itemId != loan.itemId).toList());

    //cancel the schedule for that loan
    if (!isOnLoan(loan.itemId)) {
      await NotificationService.cancelReminder(
        equipment.keys.toList().indexOf(loan.itemId),
      );
    }
  }

  Widget buildCatalogue() {
    // Convert the map entries to a list once before building
    final entries = equipment.entries.toList();

    return ListView.builder(
      padding: EdgeInsets.all(12),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        var item = entries[index];
        return Card(
          child: ListTile(
            title: Text(item.value),

            subtitle: Text(
              '${item.key} · ${isOnLoan(item.key) ? 'On loan' : 'Available'}',
            ),

            trailing: TextButton(
              onPressed: saving || hiveStorage == null || isOnLoan(item.key)
                  ? null
                  : () => borrowDialog(item.key),
              child: const Text('Borrow'),
            ),
          ),
        );
      },
    );
  }

  Widget buildLoans() {
    // Convert the map entries to a list once before building

    if (loans.isEmpty) return const Center(child: Text('No active loans'));
    return ListView.builder(
      itemCount: loans.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        var loan = loans[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        equipment[loan.itemId] ?? loan.itemId,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: getOverdue(loan.dueDateTime) ? Colors.red : Colors.green,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        getOverdue(loan.dueDateTime) ? 'Overdue' : 'Active',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),

                Text(loan.itemId),
                const SizedBox(height: 6),

                Text('User: ${getUserName(loan.userId)}'),
                const SizedBox(height: 6),

                Text('Due: ${formatDueTime(loan.dueDateTime)}'),

                const Divider(),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: loan.photoPath == null
                        ? null
                        : () => viewPhoto(loan.photoPath!),
                      child: const Text('View Photo'),
                    ),
                    FilledButton(
                      onPressed: saving ? null : () => returnLoan(loan),
                      child: const Text('Return'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  //builds the users screen with the add users button  
  Widget buildUsers() {
    return Column(
      children: [
        Expanded(
          child: users.isEmpty
              ? const Center(child: Text('No registered users'))
              : ListView.builder(
                  itemCount: users.length,
                  padding: const EdgeInsets.all(12),
                  itemBuilder: (context, index) {
                    var user = users[index];

                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.person),
                        title: Text(user.name),
                        subtitle: Text(user.id),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: ElevatedButton(
            onPressed: addUser,
            child: const Text('Add user'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    String title;
    Widget body;

    switch (screen) {
      case 0:
        title = 'Catalogue';
        break;
      case 1:
        title = 'Loans';
        break;
      case 2:
        title = 'Users';
        break;
      default:
        title = 'Catalogue';
    }

    switch (screen) {
      case 0:
        body = buildCatalogue();
        break;
      case 1:
        body = buildLoans();
        break;
      case 2:
        body = buildUsers();
        break;
      default:
        body = buildCatalogue();
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              const DrawerHeader(
                child: Text(
                  'MCAST Loans',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.inventory_2),
                title: const Text('Catalogue'),
                selected: screen == 0,
                onTap: () {
                  setState(() => screen = 0);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Loans'),
                selected: screen == 1,
                onTap: () {
                  setState(() => screen = 1);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Users'),
                selected: screen == 2,
                onTap: () {
                  setState(() => screen = 2);
                  Navigator.pop(context);
                },
              ),
              const Spacer(),
              const Divider(),

              SwitchListTile(
                title: const Text('Dark mode'),
                secondary: const Icon(Icons.dark_mode),
                value: widget.darkMode,
                onChanged: widget.onThemeChanged,
              ),
            ],
          ),
        ),
      ),
      body: body,
    );
  }

  String formatDueTime(DateTime dt) {
    final formats = MaterialLocalizations.of(context);
    final date = formats.formatMediumDate(dt);
    final time = formats.formatTimeOfDay(TimeOfDay.fromDateTime(dt));
    return '$date at $time';
  }

  String getUserName(String userId) {
    for (var user in users) {
      if (user.id == userId) {
        return user.name;
      }
    }

    return 'Unknown user';
  }

  bool getOverdue(DateTime dt) {
    return dt.isBefore(DateTime.now());
  }

  //fucnction to check battery level and take pictures before item is borrowed
  Future<String?> takePhoto() async {
    final batteryLevel = await Battery().batteryLevel;
    //check battery level
    if (batteryLevel < 15) {
      if (!mounted) return null;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Battery too low to use the camera.'),
        ),
      );

      return null;
    }

    final photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
    );

    if (photo == null) return null;

    //saves in the documents directiory so it canbe loaded from the local storage of device
    final directory = await getApplicationDocumentsDirectory();

    final savedPhoto = await File(photo.path).copy(
      '${directory.path}/${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    return savedPhoto.path;
  }

  //function to open a dialog to view the photo when the user clicks, the view photo button
  void viewPhoto(String photoPath) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Equipment condition before borrowing'),
        content: Image.file(
          File(photoPath),
          fit: BoxFit.contain,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

