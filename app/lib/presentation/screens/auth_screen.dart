import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/camera_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _isRegister = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      if (_isRegister) {
        await auth.signUp(
          _emailCtrl.text,
          _passwordCtrl.text,
          displayName: _nameCtrl.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cuenta creada. Revisá tu email si Supabase requiere confirmación.',
            ),
          ),
        );
      } else {
        await auth.signIn(_emailCtrl.text, _passwordCtrl.text);
        if (!mounted) return;
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error de autenticación: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta y Moderación')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: !authState.isSupabaseEnabled
                ? const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.offline_pin_rounded,
                            size: 40,
                            color: Colors.white70,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Modo Offline Local activo',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'La app está funcionando con la base de datos guardada '
                            'en tu dispositivo, sin requerir cuenta ni conexión a '
                            'un servidor.\n\n'
                            'Cuando la compilación incluya sincronización en la '
                            'nube, desde acá vas a poder iniciar sesión, '
                            'compartir confirmaciones y moderar aportes.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  )
                : authState.isAuthenticated
                    ? Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Sesión iniciada',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text('Email: ${authState.email ?? "-"}'),
                              Text('Rol: ${authState.role}'),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed: () => ref
                                    .read(authControllerProvider.notifier)
                                    .signOut(),
                                icon: const Icon(Icons.logout),
                                label: const Text('Cerrar sesión'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _isRegister
                                      ? 'Crear cuenta'
                                      : 'Iniciar sesión',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 14),
                                if (_isRegister) ...[
                                  TextFormField(
                                    controller: _nameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Nombre',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Email inválido'
                                          : null,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _passwordCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Contraseña',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.length < 6)
                                          ? 'Mínimo 6 caracteres'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: _loading ? null : _submit,
                                  child: Text(
                                    _loading
                                        ? 'Procesando...'
                                        : _isRegister
                                            ? 'Registrarme'
                                            : 'Entrar',
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() => _isRegister = !_isRegister);
                                  },
                                  child: Text(
                                    _isRegister
                                        ? 'Ya tengo cuenta'
                                        : 'Crear cuenta nueva',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
          ),
        ),
      ),
    );
  }
}
