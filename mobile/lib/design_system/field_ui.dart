import 'package:flutter/material.dart';
import '../constants/diseases.dart';
import '../constants/thresholds.dart';

/// Colours, type and controls of the 2026 redesign (Figma: "MaizeGuard — App
/// Redesign").
class UiColors {
  const UiColors._({
    required this.canvas,
    required this.soft,
    required this.action,
    required this.onAction,
    required this.nav,
    required this.text,
    required this.textSecondary,
    required this.border,
    required this.sickText,
    required this.healthyText,
    required this.unsureText,
  });

  final Color canvas, soft, action, onAction, nav, text, textSecondary, border;
  final Color sickText, healthyText, unsureText;

  // The blocks keep one colour in both themes, always with [ink] text on top.
  static const ink = Color(0xFF151613);
  static const brand = Color(0xFFFFD02E);
  static const sick = Color(0xFFFF9E8A);
  static const healthy = Color(0xFF9FE07F);
  static const unsure = Color(0xFFC7D3FF);
  static const seed = Color(0xFFBFE3FF);

  static const light = UiColors._(
    canvas: Colors.white,
    soft: Color(0xFFF3F3EE),
    action: ink,
    onAction: Colors.white,
    nav: ink,
    text: ink,
    textSecondary: Color(0xFF55574F),
    border: Color(0xFFDEDFD7),
    sickText: Color(0xFFA3230F),
    healthyText: Color(0xFF14662B),
    unsureText: Color(0xFF2F47B5),
  );
  static const dark = UiColors._(
    canvas: Color(0xFF121310),
    soft: Color(0xFF20221D),
    action: Colors.white,
    onAction: ink,
    nav: Color(0xFF2B2D27),
    text: Color(0xFFF6F6F1),
    textSecondary: Color(0xFFBDBFB5),
    border: Color(0xFF383A33),
    sickText: Color(0xFFFFAE9D),
    healthyText: healthy,
    unsureText: unsure,
  );

  static UiColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Type scale. Styles carry no colour: pass one with copyWith.
abstract class UiText {
  static const _f = 'Geist';
  static const display = TextStyle(
      fontFamily: _f,
      fontSize: 38,
      height: 42 / 38,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.33);
  static const title = TextStyle(
      fontFamily: _f,
      fontSize: 28,
      height: 33 / 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.7);
  static const heading = TextStyle(
      fontFamily: _f,
      fontSize: 21,
      height: 27 / 21,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.32);
  static const body = TextStyle(
      fontFamily: _f, fontSize: 17, height: 25 / 17, fontWeight: FontWeight.w400, letterSpacing: 0);
  static const strong = TextStyle(
      fontFamily: _f, fontSize: 17, height: 25 / 17, fontWeight: FontWeight.w600, letterSpacing: 0);
  static const label = TextStyle(
      fontFamily: _f, fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w500, letterSpacing: 0);
  static const tab = TextStyle(
      fontFamily: _f, fontSize: 14, height: 17 / 14, fontWeight: FontWeight.w600, letterSpacing: 0);
}

/// What a check means for the farmer. A photo the model is not sure about is
/// never shown as sick or healthy.
enum LeafStatus {
  sick('Sick', 'danger-triangle-bold', 'leaf-sick', UiColors.sick),
  healthy('Healthy', 'check-circle-bold', 'leaf-healthy', UiColors.healthy),
  unsure('Not sure', 'question-circle-bold', 'leaf-unsure', UiColors.unsure);

  const LeafStatus(this.word, this.icon, this.sticker, this.block);
  final String word, icon, sticker;
  final Color block;

  static LeafStatus of({required int classId, required double confidence}) {
    if (ConfidenceThresholds.isLow(confidence)) return unsure;
    return classId == kHealthyClassId ? healthy : sick;
  }

  Color textColor(UiColors c) => switch (this) {
        sick => c.sickText,
        healthy => c.healthyText,
        unsure => c.unsureText,
      };
}

/// "94%". Never "100%" or "0%": the model is not certain either way.
String percentLabel(double share) {
  final p = (share * 100).round();
  if (p >= 100) return '>99%';
  if (p <= 0) return '<1%';
  return '$p%';
}

/// An icon from the Solar set (assets/solar), tinted.
class SolarIcon extends StatelessWidget {
  const SolarIcon(this.name, {super.key, this.size = 24, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      ImageIcon(AssetImage('assets/solar/$name.png'), size: size, color: color);
}

class Sticker extends StatelessWidget {
  const Sticker(this.name, {super.key, required this.height});
  final String name;
  final double height;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: Image.asset('assets/stickers/$name.png', height: height));
}

enum PillKind { primary, soft, white, danger }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = PillKind.primary,
    this.loading = false,
    this.selected,
    this.onBlock = false,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final PillKind kind;
  final bool loading;

  /// Set for a choice, so screen readers announce whether it is picked.
  final bool? selected;

  /// On a colour block the button stays black in dark mode too.
  final bool onBlock;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final (bg, fg) = switch (kind) {
      PillKind.primary => onBlock ? (UiColors.ink, Colors.white) : (c.action, c.onAction),
      PillKind.soft => (c.soft, c.text),
      PillKind.white => (Colors.white, UiColors.ink),
      PillKind.danger => (UiColors.sick, UiColors.ink),
    };
    return Semantics(
      button: true,
      selected: selected,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: bg,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (loading)
                      SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
                    else if (icon != null)
                      SolarIcon(icon!, color: fg),
                    if (loading || icon != null) const SizedBox(width: 10),
                    Flexible(
                      // Shrinks to fit: wrapping would split a word in two.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: UiText.strong.copyWith(color: fg),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 48,
    this.soft = false,
  });

  final String icon;

  /// Read by screen readers and shown on long press.
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Material(
            color: soft ? c.soft : Colors.white,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Center(child: SolarIcon(icon, color: soft ? c.text : UiColors.ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded block of colour; tappable when [onTap] is set.
class Block extends StatelessWidget {
  const Block({
    super.key,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  final Color color;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null ? true : null,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// Icon, two lines and a chevron: the rows of the "More" card.
class MoreRow extends StatelessWidget {
  const MoreRow(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      this.trailing,
      this.onTap});
  final String icon;
  final String title;
  final String? subtitle;

  /// Takes the place of the chevron.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SolarIcon(icon, color: c.text),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: UiText.strong.copyWith(color: c.text)),
                  if (subtitle != null)
                    Text(subtitle!, style: UiText.label.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              SolarIcon('alt-arrow-right-linear', size: 20, color: c.text),
          ],
        ),
      ),
    );
  }
}

/// One or two buttons that stay on screen while the page scrolls.
class BottomButtons extends StatelessWidget {
  const BottomButtons({super.key, required this.main, this.side});
  final Widget main;
  final Widget? side;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: UiColors.of(context).canvas,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Expanded(flex: 8, child: main),
                if (side != null) ...[
                  const SizedBox(width: 8),
                  Expanded(flex: 5, child: side!),
                ],
              ],
            ),
          ),
        ),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.icon, required this.label});
  final String icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SolarIcon(icon, size: 20, color: UiColors.ink),
            const SizedBox(width: 7),
            Flexible(child: Text(label, style: UiText.label.copyWith(color: UiColors.ink))),
          ],
        ),
      );
}

/// A coloured note: spray safety, or why the voice is silent.
class Note extends StatelessWidget {
  const Note({super.key, required this.icon, required this.color, required this.text, this.title});
  final String icon;
  final Color color;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) => Block(
        color: color,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SolarIcon(icon, color: UiColors.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(title!, style: UiText.strong.copyWith(color: UiColors.ink)),
                  Text(text, style: UiText.body.copyWith(color: UiColors.ink)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// A sheet from the bottom, clear of the keyboard and scrollable when tall.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true, // above the tab bar
      backgroundColor: UiColors.of(context).canvas,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 28, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Builder(builder: builder),
        ),
      ),
    );

/// Asks before anything is deleted for good. True only for the delete button.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String body,
  required String keep,
  required String delete,
}) async {
  final ok = await showSheet<bool>(context, (context) {
    final c = UiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: UiText.title.copyWith(color: c.text)),
        const SizedBox(height: 6),
        Text(body, style: UiText.body.copyWith(color: c.textSecondary)),
        const SizedBox(height: 20),
        PillButton(label: keep, onPressed: () => Navigator.pop(context, false)),
        const SizedBox(height: 8),
        PillButton(
          label: delete,
          icon: 'trash-bin-minimalistic-linear',
          kind: PillKind.danger,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
  });
  return ok ?? false;
}

/// Edits one piece of text; null when closed without saving.
Future<String?> editText(
  BuildContext context, {
  required String title,
  required String initial,
  int maxLines = 1,
}) =>
    showSheet<String>(
      context,
      (_) => _EditText(title: title, initial: initial, maxLines: maxLines),
    );

class _EditText extends StatefulWidget {
  const _EditText({required this.title, required this.initial, required this.maxLines});
  final String title;
  final String initial;
  final int maxLines;

  @override
  State<_EditText> createState() => _EditTextState();
}

class _EditTextState extends State<_EditText> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: UiText.title.copyWith(color: c.text)),
        const SizedBox(height: 14),
        TextField(
          controller: _controller,
          autofocus: true,
          maxLines: widget.maxLines,
          style: UiText.body.copyWith(color: c.text),
          decoration: InputDecoration(
            filled: true,
            fillColor: c.soft,
            labelText: widget.title,
            floatingLabelBehavior: FloatingLabelBehavior.never,
            contentPadding: const EdgeInsets.all(18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: c.text, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        PillButton(
          label: 'Save',
          icon: 'check-circle-bold',
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
        ),
      ],
    );
  }
}
