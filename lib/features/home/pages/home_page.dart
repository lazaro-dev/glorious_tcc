import 'package:glorious_tcc/core/navigation/main_navigation_controller.dart';
import 'package:glorious_tcc/core/services/connectivity_service.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/services/sync_service.dart';
import 'package:glorious_tcc/features/auth/controllers/auth_controller.dart';
import 'package:glorious_tcc/features/financial/pages/financial_page.dart';
import 'package:glorious_tcc/features/inventory/pages/product_page.dart';
import 'package:glorious_tcc/features/dashboard/controllers/dashboard_controller.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'package:glorious_tcc/features/profile/pages/profile_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => MainNavigationController(),
      child: const HomePageContent(),
    );
  }
}

class HomePageContent extends StatelessWidget {
  const HomePageContent({super.key});

  static const List<String> _titles = [
    'Início',
    'Financeiro',
    'Estoque',
    'Perfil',
  ];

  @override
  Widget build(BuildContext context) {
    final navigationController = context.watch<MainNavigationController>();

    final sessionService = context.watch<SessionService>();
    final authController = context.watch<AuthController>();

    final selectedIndex = navigationController.selectedIndex;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Sair',
            onPressed: authController.isLoading
                ? null
                : () => context.read<AuthController>().logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: selectedIndex,
        children: [
          ChangeNotifierProvider(
            create: (context) => DashboardController(
              financialService: context.read<FinancialTransactionService>(),
              productService: context.read<ProductService>(),
              syncService: context.read<SyncService>(),
            )..loadDashboard(),
            child: _HomeContent(
              userName: sessionService.currentUser?.name ?? 'usuário',
              isOnline: sessionService.isOnline,
            ),
          ),
          const FinancialPage(),
          ProductPage(),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected:
            context.read<MainNavigationController>().selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Financeiro',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Produto',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

class _HomeContent extends StatefulWidget {
  final String userName;
  final bool isOnline;

  const _HomeContent({
    required this.userName,
    required this.isOnline,
  });

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  MainNavigationController? _navigationController;
  int? _previousIndex;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final navigationController = context.read<MainNavigationController>();

    if (_navigationController != navigationController) {
      _navigationController?.removeListener(_onNavigationChanged);

      _navigationController = navigationController;
      _previousIndex = navigationController.selectedIndex;

      navigationController.addListener(_onNavigationChanged);
    }
  }

  void _onNavigationChanged() {
    final currentIndex = _navigationController!.selectedIndex;

    if (_previousIndex != 0 && currentIndex == 0) {
      context.read<DashboardController>().loadDashboard();
    }

    _previousIndex = currentIndex;
  }

  @override
  void dispose() {
    _navigationController?.removeListener(_onNavigationChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DashboardController>();
    final isServerReachable =
        context.watch<ConnectivityService>().isServerReachable;

    // A sincronização exige login online (token) e servidor acessível.
    final canSynchronize = widget.isOnline && isServerReachable == true;

    if (controller.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (controller.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              const Text('Não foi possível carregar o dashboard.'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: controller.loadDashboard,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: controller.loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Olá, ${widget.userName}!',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          const Text('Bem-vindo ao Glorious.'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          switch (isServerReachable) {
                            true => Icons.wifi,
                            false => Icons.wifi_off,
                            null => Icons.wifi_find,
                          },
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            switch (isServerReachable) {
                              true => 'Conectado ao servidor',
                              false => 'Servidor indisponível',
                              null => 'Verificando conexão...',
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          widget.isOnline ? Icons.verified_user : Icons.lock,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.isOnline
                                ? 'Login online'
                                : 'Login offline (credencial local)',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: !canSynchronize || controller.isSyncing
                    ? null
                    : () async {
                        final success = await controller.synchronize();

                        if (!context.mounted) return;

                        final message = success
                            ? 'Sincronização concluída com sucesso!'
                            : controller.syncErrorMessage ??
                                'Não foi possível sincronizar os dados.';

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(message),
                          ),
                        );
                      },
                child: controller.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sync, size: 18),
                          SizedBox(width: 8),
                          Text('Sincronizar'),
                        ],
                      ),
              ),
            ],
          ),
          if (!widget.isOnline && isServerReachable == true) ...[
            const SizedBox(height: 8),
            Text(
              'Sessão iniciada sem conexão. Para sincronizar, saia e entre '
              'novamente com a conexão disponível.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          _DashboardCard(
            title: 'Saldo geral',
            value: _formatCurrency(controller.balance),
            icon: Icons.account_balance_wallet_outlined,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DashboardCard(
                  title: 'Receitas do mês',
                  value: _formatCurrency(controller.monthlyIncome),
                  icon: Icons.trending_up,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashboardCard(
                  title: 'Despesas do mês',
                  value: _formatCurrency(controller.monthlyExpenses),
                  icon: Icons.trending_down,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _DashboardCard(
            title: 'Produtos cadastrados',
            value: controller.productCount.toString(),
            icon: Icons.inventory_2_outlined,
          ),
          const SizedBox(height: 24),
          Text(
            'Acesso rápido',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QuickAccessButton(
                  label: 'Financeiro',
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => _navigateTo(context, 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickAccessButton(
                  label: 'Estoque',
                  icon: Icons.inventory_2_outlined,
                  onTap: () => _navigateTo(context, 2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _navigateTo(BuildContext context, int index) {
    context.read<MainNavigationController>().selectTab(index);
  }

  String _formatCurrency(int amount) {
    final value = (amount / 100).toStringAsFixed(2);
    final parts = value.split('.');

    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'R\$ $integerPart,${parts[1]}';
  }
}

class _DashboardCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _DashboardCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 28),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAccessButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickAccessButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, size: 28),
              const SizedBox(height: 8),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComingSoonPage extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;

  const _ComingSoonPage({
    required this.title,
    required this.description,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64),
            const SizedBox(height: 24),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text('Em desenvolvimento'),
          ],
        ),
      ),
    );
  }
}
