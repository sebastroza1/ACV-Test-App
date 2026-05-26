import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/cardiovascular_cubit.dart';

class CardiovascularHistoryPage extends StatelessWidget { const CardiovascularHistoryPage({super.key}); static const routeName='/cardio-history';
  @override Widget build(BuildContext context){return Scaffold(appBar:AppBar(title:const Text('Historial cardiovascular')),body:BlocBuilder<CardiovascularCubit,CardiovascularState>(builder:(c,s){return ListView(children:s.history.map((m)=>ListTile(title:Text('${m.dateKey} ${m.period.name}'),subtitle:Text('PA: ${m.averageSystolic?.toString() ?? 'no registrada'}/${m.averageDiastolic?.toString() ?? 'no registrada'} | Pulso: ${m.averageHeartRate?.toString() ?? 'no registrado'}'),trailing:Text(m.cardiovascularStatus.name))).toList());}));}
}
