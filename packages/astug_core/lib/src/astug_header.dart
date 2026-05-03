import 'package:flutter/material.dart';

import 'constants.dart';

/// Header azul com o nome "ASTUG", um subtítulo opcional e um avatar circular
/// à direita. O avatar é tocável para, no futuro, abrir o seletor de foto.
class AstugHeader extends StatelessWidget implements PreferredSizeWidget {
  const AstugHeader({
    super.key,
    this.subtitle,
    this.onAvatarTap,
    this.avatarImage,
    this.initials,
    this.actions = const [],
  });

  final String? subtitle;
  final VoidCallback? onAvatarTap;

  /// Imagem do avatar. Se `null`, mostra iniciais ou um ícone.
  final ImageProvider? avatarImage;

  /// Iniciais mostradas se não houver imagem (ex.: "WS"). Se vazio, usa ícone.
  final String? initials;

  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(92);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Material(
      color: Colors.transparent,
      child: Container(
        height: preferredSize.height + mq.padding.top,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kAstugBlue, kAstugBlueDark],
          ),
        ),
        padding: EdgeInsets.only(
          top: mq.padding.top,
          left: 16,
          right: 12,
          bottom: 12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'ASTUG',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
            ...actions,
            const SizedBox(width: 8),
            _Avatar(
              onTap: onAvatarTap,
              image: avatarImage,
              initials: initials,
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({this.onTap, this.image, this.initials});

  final VoidCallback? onTap;
  final ImageProvider? image;
  final String? initials;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipOval(
              child: image != null
                  ? Image(image: image!, fit: BoxFit.cover)
                  : Center(
                      child: initials != null && initials!.trim().isNotEmpty
                          ? Text(
                              initials!.trim(),
                              style: const TextStyle(
                                color: kAstugBlueDark,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : const Icon(
                              Icons.person,
                              color: kAstugBlueDark,
                              size: 28,
                            ),
                    ),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kAstugBlue,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.edit, color: Colors.white, size: 10),
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo placeholder — mostra uma mensagem e pode ser reutilizado quando
/// ligares câmara/galeria para definir a foto do utilizador.
Future<void> showAstugAvatarPlaceholder(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Foto de perfil'),
      content: const Text(
        'Em breve poderá escolher uma foto da câmara ou da galeria.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
