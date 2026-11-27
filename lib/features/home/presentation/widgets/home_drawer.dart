import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeDrawer extends StatelessWidget {
  final String firstName;
  final String lastName;
  final String email;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenWorkoutHistory;
  final VoidCallback onOpenAiReport;
  final Future<void> Function() onLogout;

  const HomeDrawer({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.selectedIndex,
    required this.onSelectTab,
    required this.onOpenWorkoutHistory,
    required this.onOpenAiReport,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF2ECC71), Color(0xFF27AE60)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Text(
                firstName.isNotEmpty ? firstName[0] : 'G',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF27AE60),
                  fontWeight: FontWeight.bold,
                  fontSize: 28,
                ),
              ),
            ),
            accountName: Text(
              '$firstName $lastName'.trim(),
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                color: Colors.white.withOpacity(0.9),
                fontSize: 16,
              ),
            ),
            accountEmail: Text(
              email,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
          ),
          ListTile(
            leading: Icon(
              Icons.space_dashboard_rounded,
              color: selectedIndex == 0
                  ? const Color(0xFF27AE60)
                  : Colors.grey[600],
            ),
            title: Text(
              'Dashboard',
              style: GoogleFonts.poppins(
                fontWeight:
                    selectedIndex == 0 ? FontWeight.bold : FontWeight.normal,
                color: selectedIndex == 0
                    ? const Color(0xFF27AE60)
                    : const Color(0xFF1E272C),
              ),
            ),
            selected: selectedIndex == 0,
            onTap: () => onSelectTab(0),
          ),
          ListTile(
            leading: Icon(
              Icons.fitness_center_rounded,
              color: selectedIndex == 1
                  ? const Color(0xFF27AE60)
                  : Colors.grey[600],
            ),
            title: Text(
              'Workouts',
              style: GoogleFonts.poppins(
                fontWeight:
                    selectedIndex == 1 ? FontWeight.bold : FontWeight.normal,
                color: selectedIndex == 1
                    ? const Color(0xFF27AE60)
                    : const Color(0xFF1E272C),
              ),
            ),
            selected: selectedIndex == 1,
            onTap: () => onSelectTab(1),
          ),
          ListTile(
            leading: Icon(
              Icons.history_rounded,
              color: Colors.grey[600],
            ),
            title: Text(
              'Workout History',
              style: GoogleFonts.poppins(
                color: const Color(0xFF1E272C),
              ),
            ),
            onTap: onOpenWorkoutHistory,
          ),
          ListTile(
            leading: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF27AE60),
            ),
            title: Row(
              children: [
                Text(
                  'AI Health Report',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1E272C),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF27AE60).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'AI',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF27AE60),
                    ),
                  ),
                ),
              ],
            ),
            onTap: onOpenAiReport,
          ),
          const Spacer(),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            title: Text(
              'Logout',
              style: GoogleFonts.poppins(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: onLogout,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
