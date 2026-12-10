import 'package:glorious_tcc/core/services/connectivity_service.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sessionService = context.watch<SessionService>();
    final user = sessionService.currentUser;
    final isServerReachable =
        context.watch<ConnectivityService>().isServerReachable;

    if (user == null) {
      return const Center(
        child: Text('Nenhum usuário autenticado.'),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 16),

        const CircleAvatar(
          radius: 42,
          child: Icon(
            Icons.person_outline,
            size: 42,
          ),
        ),

        const SizedBox(height: 16),

        Text(
          user.name ?? '-',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 24),

        _ProfileInfoTile(
          icon: Icons.person_outline,
          title: 'Nome',
          value: user.name ?? '-',
        ),

        _ProfileInfoTile(
          icon: Icons.email_outlined,
          title: 'E-mail',
          value: user.email,
        ),

        _ProfileInfoTile(
          icon: Icons.fingerprint,
          title: 'Identificador da conta',
          value: user.uuid,
        ),

        _ProfileInfoTile(
          icon: sessionService.isOnline
              ? Icons.verified_user_outlined
              : Icons.lock_outline,
          title: 'Autenticação',
          value: sessionService.isOnline
              ? 'Online (servidor)'
              : 'Offline (credencial local)',
        ),

        _ProfileInfoTile(
          icon: switch (isServerReachable) {
            true => Icons.wifi,
            false => Icons.wifi_off,
            null => Icons.wifi_find,
          },
          title: 'Conexão com o servidor',
          value: switch (isServerReachable) {
            true => 'Disponível',
            false => 'Indisponível',
            null => 'Verificando...',
          },
        ),
      ],
    );
  }
}

class _ProfileInfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ProfileInfoTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(value),
      ),
    );
  }
}