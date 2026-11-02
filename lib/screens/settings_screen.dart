import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../provider/theme_provider.dart';
import 'login_screen.dart';


class SettingsScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    return Scaffold(
      appBar: AppBar(title: Text('Settings',style: TextStyle(fontWeight: FontWeight.bold),)),
      body: ListView(children: [
        SwitchListTile(
          title: Text('Dark Mode'),
          value: themeProvider.themeMode == ThemeMode.dark,
          onChanged: (val) => themeProvider.toggleTheme(val),activeThumbColor: Color(0xff00A6C7),
        ),


        ListTile(
          leading: Icon(Icons.logout, color: Color(0xff00A6C7),),
          title: Text('Logout', style: TextStyle(color: Colors.red)),
          onTap: () async {
            await supabase.auth.signOut();
            Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => LoginScreen()), (route) => false);
          },
        ),
      ]),
    );
  }
}
