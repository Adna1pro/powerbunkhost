import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/charger_config.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/charger_summary_card.dart';

Color get _ink => Tk.text;
Color get _muted => Tk.text2;
Color get _purple => Tk.text;
Color get _border => Tk.border;
Color get _tint => Tk.surface2;
TextStyle _type(double size, {FontWeight weight = FontWeight.w400, Color? color}) => TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, fontWeight: weight, color: color ?? _ink);
Widget _layout(BuildContext context, {required int step, required String title, required String desc, required bool enabled, required VoidCallback next, required Widget child}) => Scaffold(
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
      Padding(padding: const EdgeInsets.fromLTRB(18,10,18,16), child: Semantics(button: true, enabled: enabled, child: Container(height: 52,width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),color: enabled ? null : PbColors.faint,gradient: enabled ? LinearGradient(colors: [PbColors.ink,PbColors.ink,PbColors.ink]) : null),
          child: Material(color: Colors.transparent,borderRadius: BorderRadius.circular(12),clipBehavior: Clip.antiAlias,child: InkWell(onTap: enabled ? next : null,child: Center(child: Text('Continue',style: _type(16,weight: FontWeight.w500,color: PbColors.white)))))))),
    ])));
Widget _summary(String title,String subtitle,String origin) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(border: Border.all(color: _border),borderRadius: BorderRadius.circular(12)),child: Row(children: [
  Container(width: 44,height: 44,decoration: BoxDecoration(color: _tint,borderRadius: BorderRadius.circular(10)),child: Icon(Icons.ev_station_outlined,color: _purple)),const SizedBox(width: 12),Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text(title,style: _type(15,weight: FontWeight.w600)),const SizedBox(height: 3),Text(subtitle,style: _type(12,color: _muted)),const SizedBox(height: 5),Text(origin,style: _type(11,color: _purple))]))]));

class PriceScreen extends ConsumerStatefulWidget {
  final int index;
  const PriceScreen({super.key,required this.index});
  @override ConsumerState<PriceScreen> createState()=>_PriceState();
}
class _PriceState extends ConsumerState<PriceScreen> {
  late final TextEditingController _ctl;
  @override void initState(){super.initState();final cs=ref.read(regProvider).chargers;var t='';if(widget.index<cs.length && cs[widget.index].cat!=null){final c=cs[widget.index];t='${c.price ?? ChargerConfig.of(c.cat!).def}';}_ctl=TextEditingController(text:t);}
  @override void dispose(){_ctl.dispose();super.dispose();}
  int? get _v=>int.tryParse(_ctl.text);
  void _setText(int n){final s='$n';_ctl.value=TextEditingValue(text:s,selection:TextSelection.collapsed(offset:s.length));setState((){});}
  @override Widget build(BuildContext context){
    final reg=ref.watch(regProvider);final i=widget.index;
    if(i>=reg.chargers.length || reg.chargers[i].cat==null)return const SizedBox.shrink();
    final c=reg.chargers[i];final spec=ChargerConfig.of(c.cat!);final v=_v;final valid=v!=null && v>=spec.min && v<=spec.max;
    final sliderValue=(v ?? spec.def).clamp(spec.min,spec.max).toDouble();
    return _layout(context,step:4,title:'Set Charging Price',desc:'Choose how much you want to charge drivers.',enabled:valid,next:(){ref.read(regProvider.notifier).setPrice(i,v!);goPrice(context,ref,i+1);},child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      _summary('${reg.chargers.length>1 ? 'Charger ${i+1} · ' : ''}${chargerTypeLabel(c)}','Reference power: ${spec.power}', c.p1 == Phase1Charger.unknown ? 'Identified after host onboarding' : 'Charger type selected during host onboarding'),const SizedBox(height:18),
      Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(border:Border.all(color:valid ? _border : Colors.redAccent),borderRadius:BorderRadius.circular(16)),child:Column(children:[
        Text('Your charging price',style:_type(13,color:_muted)),const SizedBox(height:10),
        Row(children:[_adjust(Icons.remove,sliderValue>spec.min ? ()=>_setText(((v ?? spec.def)-1).clamp(spec.min,spec.max).toInt()):null),Expanded(child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.center,children:[
          Text('₹',style:_type(28,weight:FontWeight.w600).copyWith(fontFamilyFallback:const ['Roboto','Noto Sans'])),
          SizedBox(width:(_ctl.text.length.clamp(2, 6).toInt()*21).toDouble(),child:TextField(controller:_ctl,textAlign:TextAlign.center,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(6)],onChanged:(_)=>setState((){}),style:_type(32,weight:FontWeight.w600),decoration:const InputDecoration(filled:false,isDense:true,border:InputBorder.none,enabledBorder:InputBorder.none,focusedBorder:InputBorder.none,contentPadding:EdgeInsets.symmetric(vertical:8),hintText:'0'))),
          Text(' /kWh',style:_type(12,color:_muted)),
        ])))),_adjust(Icons.add,sliderValue<spec.max ? ()=>_setText(((v ?? spec.def)+1).clamp(spec.min,spec.max).toInt()):null)]),
        const SizedBox(height:12),SliderTheme(data:SliderTheme.of(context).copyWith(activeTrackColor:_purple,inactiveTrackColor:PbColors.line,thumbColor:_purple,overlayColor:_purple.withValues(alpha: .10),trackHeight:4),child:Slider(min:spec.min.toDouble(),max:spec.max.toDouble(),divisions:spec.max>spec.min ? spec.max-spec.min : null,value:sliderValue,onChanged:spec.max>spec.min ? (n)=>_setText(n.round()):null)),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('₹${spec.min}',style:_type(13,color:_muted)),Text('₹${spec.max}',style:_type(13,color:_muted))]),
        const SizedBox(height:8),Text(valid ? 'Allowed price range per kWh' : 'Enter a whole price between ₹${spec.min} and ₹${spec.max}.',textAlign:TextAlign.center,style:_type(11,color:valid ? _muted : Colors.red.shade700)),
      ])),const SizedBox(height:14),
      Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:_tint,borderRadius:BorderRadius.circular(12)),child:Row(children:[Icon(Icons.lightbulb_outline,color:_purple,size:24),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Recommended price',style:_type(12,color:_muted)),Text('₹${spec.def} /kWh',style:_type(20,weight:FontWeight.w600,color:_purple))])),TextButton(onPressed:()=>_setText(spec.def),child:Text('Reset',style:_type(13,weight:FontWeight.w600,color:_purple)))])),
      const SizedBox(height:16),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.info_outline,size:18,color:_muted),const SizedBox(width:8),Expanded(child:Text('1 unit = 1 kWh of electricity. This price is provisional. Metering and billing details will be confirmed later. You can update your price anytime.',style:_type(12,color:_muted)))])
    ]));
  }
}
Widget _adjust(IconData icon,VoidCallback? tap)=> SizedBox(width:44,height:44,child:OutlinedButton(style:OutlinedButton.styleFrom(padding:EdgeInsets.zero,foregroundColor:_purple,side:BorderSide(color:_border),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),onPressed:tap,child:Icon(icon,size:22)));
