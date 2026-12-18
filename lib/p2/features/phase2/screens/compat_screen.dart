import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/charger_config.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/gun_actions.dart';
import '../widgets/guns_section.dart';
import '../state/registration_controller.dart';
import '../widgets/charger_summary_card.dart';

Color get _ink => Tk.text;
Color get _muted => Tk.text2;
Color get _purple => Tk.text;
Color get _border => Tk.border;
Color get _tint => Tk.surface2;
TextStyle _type(double size, {FontWeight weight = FontWeight.w400, Color? color}) => TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, fontWeight: weight, color: color ?? _ink);
Widget _layout(BuildContext context, {required int step, required String title, required String desc, required bool enabled, required VoidCallback next, required Widget child, String? missing}) => Scaffold(
    backgroundColor: PbColors.white,
    body: SafeArea(child: Column(children: [
      SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [
        Text('Powerbunk', style: _type(20, weight: FontWeight.w600)),
        Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: Icon(Icons.arrow_back, color: _ink), onPressed: () { if (context.canPop()) context.pop(); })),
      ])),
      Divider(height: 1, color: _border),
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18,14,18,20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Step $step of 7', style: _type(12,color: _muted)),
        const SizedBox(height: 7),
        ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: step/7, minHeight: 5, backgroundColor: PbColors.line, color: _ink)),
        const SizedBox(height: 20), Text(title, style: _type(24,weight: FontWeight.w600).copyWith(height: 1.25)),
        const SizedBox(height: 6), Text(desc,style: _type(13,color: _muted)), const SizedBox(height: 20), child,
      ]))),
      // A line under the grey button says what is missing. (H2)
      if (!enabled && missing != null) Padding(padding: const EdgeInsets.fromLTRB(18,10,18,0), child: Text(missing, textAlign: TextAlign.center, style: _type(12.5, color: _muted))),
      Padding(padding: const EdgeInsets.fromLTRB(18,10,18,16), child: Semantics(button: true, enabled: enabled, child: Container(height: 52,width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),color: enabled ? null : PbColors.faint,gradient: enabled ? LinearGradient(colors: [PbColors.ink,PbColors.ink,PbColors.ink]) : null),
          child: Material(color: Colors.transparent,borderRadius: BorderRadius.circular(12),clipBehavior: Clip.antiAlias,child: InkWell(onTap: enabled ? next : null,child: Center(child: Text('Continue',style: _type(16,weight: FontWeight.w500,color: PbColors.white)))))))),
    ])));
Widget _summary(String title,String subtitle) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(border: Border.all(color: _border),borderRadius: BorderRadius.circular(12)),child: Row(children: [
  Container(width: 44,height: 44,decoration: BoxDecoration(color: _tint,borderRadius: BorderRadius.circular(10)),child: Icon(Icons.ev_station_outlined,color: _purple)),const SizedBox(width: 12),Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text(title,style: _type(15,weight: FontWeight.w600)),const SizedBox(height: 3),Text(subtitle,style: _type(12,color: _muted))]))]));

class CompatScreen extends ConsumerStatefulWidget {
  final int index;
  const CompatScreen({super.key, required this.index});
  @override ConsumerState<CompatScreen> createState() => _CompatState();
}
class _CompatState extends ConsumerState<CompatScreen> {
  bool _showConn = true, _needCat = true;
  @override void initState() { super.initState(); final cs = ref.read(regProvider).chargers; if(widget.index < cs.length) { final fr = ref.read(fromReviewProvider); _showConn = fr || !connectorComplete(cs[widget.index]); _needCat = fr || cs[widget.index].cat == null; } }
  @override Widget build(BuildContext context) {
    final reg = ref.watch(regProvider); final i = widget.index;
    if(i >= reg.chargers.length) return const SizedBox.shrink();
    final c = reg.chargers[i]; final ctrl = ref.read(regProvider.notifier);
    final isSocket = c.p1 == Phase1Charger.socket, isDcCase = c.p1 == Phase1Charger.dc;
    final isDcConn = isDcCase || ChargerConfig.isDc(c.cat); final pend = pending(c);
    final showCat = (isSocket || isDcCase) && _needCat;
    final showConn = !isSocket && (_showConn || !connectorComplete(c)) && !(isDcCase && pend);
    final canContinue = isSocket ? (c.cat != null || pend) : isDcCase ? (pend || (c.cat != null && c.conn.isNotEmpty)) : c.conn.isNotEmpty;
    Widget dc(ChargerCat cat,String t,String s) => _tile(t,s,'charger_dc',c.cat == cat,()=>ctrl.setCat(i,cat));
    Widget conn(String id,String t,String s,String img) => _tile(t,s,img,c.conn.contains(id),()=>ctrl.toggleConnector(i,id));
    return _layout(context,step: 3,title: isDcCase ? 'DC Charger Details' : 'Charger Compatibility',desc: isSocket ? 'Tell us which socket you have.' : isDcCase ? 'Select the charging power of your charger.' : 'Which connector does your charger have?',enabled: canContinue && gunsAndSerialOk(c) && (!c.conn.contains('other') || c.otherConnector.trim().isNotEmpty),missing: !canContinue ? 'Pick an option above to continue.' : gunsAndSerialMissing(c) ?? (c.conn.contains('other') && c.otherConnector.trim().isEmpty ? 'Type the name of your connector.' : null),next: ()=>goCompatNext(context,ref,i),child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
      _summary('${reg.chargers.length > 1 ? 'Charger ${i+1} · ' : ''}${chargerTypeLabel(c)}','Selected from earlier'),const SizedBox(height: 20),
      if(showCat && isSocket) ...[
        _heading('Which socket do you have?'),_grid([
          _tile('6A Socket','Regular household plug point','sock_6a',c.cat == ChargerCat.socket6a,()=>ctrl.setCat(i,ChargerCat.socket6a)),
          _tile('16A Socket','Heavy-duty plug point','sock_16a',c.cat == ChargerCat.socket16a,()=>ctrl.setCat(i,ChargerCat.socket16a))]),
        const SizedBox(height: 10),_option(Icons.help_outline,"I don't know my socket type","We'll help identify it",pend,()=>ctrl.markUnknown(i))],
      if(showCat && isDcCase) ...[
        _heading('Choose Charging Power'),_grid([dc(ChargerCat.dcStandard,'15–30 kW','Standard DC charging'),dc(ChargerCat.dcFast,'30–60 kW','Fast DC charging'),dc(ChargerCat.dcSuper,'60–120 kW','Super-fast charging'),dc(ChargerCat.dcUltra,'120–350+ kW','Ultra-fast charging')]),const SizedBox(height: 10),_option(Icons.help_outline,"I don't know","We'll help identify it",pend,()=>ctrl.markUnknown(i))],
      if(showConn) ...[
        if(showCat) const SizedBox(height: 20),_heading('Connector Type',isDcConn ? 'Select all that apply' : 'Select one'),
        _grid(isDcConn ? [conn('ccs2','CCS2','Common DC connector','conn_ccs2'),conn('chademo','CHAdeMO','Older DC standard','conn_chademo'),conn('gbt','GB/T DC','Used on some imports','conn_gbt')] : [conn('type1','Type 1','5-pin connector','conn_type1'),conn('type2','Type 2','7-pin connector','conn_type2')]),const SizedBox(height: 10),
        _option(Icons.more_horiz,'Other',null,c.conn.contains('other'),()=>ctrl.toggleConnector(i,'other')),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.topCenter,
          curve: Curves.easeInOut,
          child: c.conn.contains('other') ? Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tell us your connector type', style: _type(13, weight: FontWeight.w500)),
              const SizedBox(height: 8),
              TextFormField(
                key: ValueKey('other_connector_${c.id}'),
                initialValue: c.otherConnector,
                onChanged: (value) => ctrl.setOtherConnector(i, value),
                maxLength: 100, minLines: 1, maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                style: _type(13),
                decoration: InputDecoration(
                  hintText: 'Enter connector name or describe it...',
                  hintStyle: _type(12, color: _muted),
                  filled: true, fillColor: PbColors.white,
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _purple, width: 1.5)),
                ),
              ),
              Text('Enter the name mentioned on your charger, if available.', style: _type(11, color: _muted)),
            ]),
          ) : const SizedBox.shrink(),
        ),const SizedBox(height: 10),_option(Icons.help_outline,"I don't know my connector","We'll verify it with your charger model.",c.conn.contains('idk'),()=>ctrl.toggleConnector(i,'idk'))],
      GunsSection(index: i),
    ]));
  }
}
Widget _heading(String title,[String? hint]) => Padding(padding: const EdgeInsets.only(bottom: 12),child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text(title,style: _type(16,weight: FontWeight.w600)),if(hint != null) Text(hint,style: _type(12,color: _muted))]));
Widget _grid(List<Widget> kids) => LayoutBuilder(builder: (context,box) { final w = box.maxWidth; final columns = w < 260 ? 1 : 2; return Wrap(spacing: 12,runSpacing: 12,children: [for(final k in kids) SizedBox(width: (w-12*(columns-1))/columns,child:k)]); });
Widget _indicator(bool selected) => Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,size: 20,color: selected ? _purple : PbColors.faint);
Widget _tile(String title,String sub,String asset,bool selected,VoidCallback tap) => Semantics(selected: selected,button: true,child: Material(color: selected ? _tint : PbColors.white,shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),side: BorderSide(color: selected ? _purple : _border,width: selected ? 1.5 : 1)),clipBehavior: Clip.antiAlias,child: InkWell(onTap: tap,child: Padding(padding: const EdgeInsets.all(10),child: Column(children: [Align(alignment: Alignment.centerRight,child: _indicator(selected)),Image.asset('assets/images/$asset.png',height: 78,width: double.infinity,fit: BoxFit.contain,errorBuilder: (_,__,___)=> SizedBox(height:78,child: Center(child: Text('Image unavailable',textAlign: TextAlign.center,style: _type(11,color: _muted))))),const SizedBox(height: 8),Text(title,textAlign: TextAlign.center,style: _type(14,weight: FontWeight.w600)),const SizedBox(height: 4),Text(sub,textAlign: TextAlign.center,style: _type(11,color: _muted))])))));
Widget _option(IconData icon,String title,String? sub,bool selected,VoidCallback tap) => Semantics(selected: selected,button: true,child: Material(color: selected ? _tint : PbColors.white,shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),side: BorderSide(color: selected ? _purple : _border)),clipBehavior: Clip.antiAlias,child: InkWell(onTap: tap,child: Padding(padding: const EdgeInsets.all(12),child: Row(children: [Icon(icon,color: _purple,size: 24),const SizedBox(width: 12),Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text(title,style: _type(13,weight: FontWeight.w500)),if(sub != null) Text(sub,style: _type(11,color: _muted))])),const SizedBox(width: 8),_indicator(selected)])))));
