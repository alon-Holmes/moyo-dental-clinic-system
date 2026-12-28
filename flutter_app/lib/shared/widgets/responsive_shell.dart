import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';

class ResponsiveDestination {
  final IconData icon;
  final String label;
  const ResponsiveDestination({required this.icon, required this.label});
}

class ResponsiveAdminShell extends StatelessWidget {
  final String title;
  final String roleBadge;
  final List<ResponsiveDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<Widget> actions;
  final Widget body;
  final Widget? floatingActionButton;

  const ResponsiveAdminShell({
    super.key,
    required this.title,
    required this.roleBadge,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    this.actions = const [],
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1024;
    final isTablet = width >= 680 && width < 1024;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!isDesktop && !isTablet) {
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Image.asset('assets/images/dental_clinic_logo.jpg', width: 28, height: 28),
              const SizedBox(width: 10),
              Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
            ],
          ),
          actions: actions,
        ),
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          destinations: destinations
              .take(5)
              .map((d) => NavigationDestination(icon: Icon(d.icon), label: d.label))
              .toList(),
        ),
      );
    }

    return Scaffold(
      floatingActionButton: floatingActionButton,
      body: Row(
        children: [
          Container(
            width: isDesktop ? 248 : 84,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              border: Border(
                right: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: Row(
                    mainAxisAlignment: isDesktop ? MainAxisAlignment.start : MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/dental_clinic_logo.jpg', width: 34, height: 34),
                      ),
                      if (isDesktop) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Moyo Dental',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              Text(
                                roleBadge,
                                style: const TextStyle(color: AppColors.skyBlue, fontSize: 11.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    itemCount: destinations.length,
                    itemBuilder: (context, index) {
                      final d = destinations[index];
                      final selected = index == selectedIndex;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: InkWell(
                          onTap: () => onSelected(index),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isDesktop ? 14 : 0,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              gradient: selected ? AppColors.primaryGradient : null,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: isDesktop ? MainAxisAlignment.start : MainAxisAlignment.center,
                              children: [
                                Icon(
                                  d.icon,
                                  size: 20,
                                  color: selected
                                      ? Colors.white
                                      : Theme.of(context).textTheme.bodyMedium?.color,
                                ),
                                if (isDesktop) ...[
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      d.label,
                                      style: TextStyle(
                                        color: selected ? Colors.white : null,
                                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    border: Border(
                      bottom: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(title, style: Theme.of(context).textTheme.titleLarge),
                      const Spacer(),
                      ...actions,
                    ],
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
