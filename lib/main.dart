
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:sqflite/sqflite.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const categories = ['غذا','حمل‌ونقل','خرید','خانه','سلامت','سرگرمی','قبوض','سایر'];
const accent = Color(0xFF5267E8);
const ink = Color(0xFF17233C);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.instance.open();
  await ReminderService.instance.initialize();
  runApp(const ExpenseApp());
}

class ExpenseApp extends StatelessWidget {
  const ExpenseApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'دخل‌وخرج',
    theme: ThemeData(useMaterial3:true, colorScheme:ColorScheme.fromSeed(seedColor:accent),
      scaffoldBackgroundColor:const Color(0xFFF6F7FB),
      cardTheme:CardThemeData(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)))),
    builder:(context,child)=>Directionality(
      textDirection: ui.TextDirection.rtl,
      child: child ?? const SizedBox(),
    ),
    home:const HomePage(),
  );
}

class AppDb {
  AppDb._();
  static final instance=AppDb._();
  Database? db;
  Future<void> open() async {
    final path=await getDatabasesPath();
    db=await openDatabase(p.join(path,'expenses_local.db'),version:1,onCreate:(d,v) async {
      await d.execute('''CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT,amount INTEGER NOT NULL,category TEXT NOT NULL,note TEXT NOT NULL DEFAULT '',created_at TEXT NOT NULL)''');
      await d.execute('''CREATE TABLE debts(id INTEGER PRIMARY KEY AUTOINCREMENT,person TEXT NOT NULL,kind TEXT NOT NULL,amount INTEGER NOT NULL,note TEXT NOT NULL DEFAULT '',created_at TEXT NOT NULL)''');
      await d.execute('''CREATE TABLE debt_payments(id INTEGER PRIMARY KEY AUTOINCREMENT,debt_id INTEGER NOT NULL,amount INTEGER NOT NULL,created_at TEXT NOT NULL)''');
      await d.execute('CREATE TABLE user_categories(name TEXT PRIMARY KEY)');
    });
  }
  Future<List<Map<String,dynamic>>> expenses()=>db!.query('expenses',orderBy:'created_at DESC');
  Future<List<Map<String,dynamic>>> debts()=>db!.query('debts',orderBy:'created_at DESC');
  Future<void> addExpense(int amount,String category,String note)=>db!.insert('expenses',{'amount':amount,'category':category,'note':note,'created_at':DateTime.now().toIso8601String()});
  Future<void> deleteExpense(int id)=>db!.delete('expenses',where:'id=?',whereArgs:[id]);
  Future<void> addDebt(String person,String kind,int amount,String note) async {
    final found=await db!.query('debts',where:'person=? AND kind=?',whereArgs:[person.trim(),kind]);
    if(found.isEmpty) {
      await db!.insert('debts',{'person':person.trim(),'kind':kind,'amount':amount,'note':note,'created_at':DateTime.now().toIso8601String()});
    } else {
      await db!.update('debts',{'amount':(found.first['amount'] as int)+amount,'note':note.isEmpty?found.first['note']:note},where:'id=?',whereArgs:[found.first['id']]);
    }
  }
  Future<int> paid(int id) async {
    final r=await db!.rawQuery('SELECT COALESCE(SUM(amount),0) total FROM debt_payments WHERE debt_id=?',[id]);
    return (r.first['total'] as int?)??0;
  }
  Future<void> settle(int id,int amount)=>db!.insert('debt_payments',{'debt_id':id,'amount':amount,'created_at':DateTime.now().toIso8601String()});
  Future<void> addCategory(String name)=>db!.insert('user_categories',{'name':name},conflictAlgorithm:ConflictAlgorithm.ignore);
  Future<List<String>> allCategories() async {
    final rows=await db!.query('user_categories',orderBy:'name');
    return [...categories,...rows.map((e)=>e['name'] as String)].toSet().toList();
  }
}

class ReminderService {
  ReminderService._();
  static final instance=ReminderService._();
  final plugin=FlutterLocalNotificationsPlugin();
  Future<void> initialize() async {
    tzdata.initializeTimeZones();
    try {
      final zone=await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone));
    } catch (_) {}
    await plugin.initialize(const InitializationSettings(
      android:AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS:DarwinInitializationSettings()));
  }
  Future<void> schedule() async {
    final now=tz.TZDateTime.now(tz.local);
    var next=tz.TZDateTime(tz.local,now.year,now.month,now.day,20);
    if(next.isBefore(now)) next=next.add(const Duration(days:1));
    await plugin.zonedSchedule(1,'یادآوری ثبت هزینه‌ها','هزینه‌های امروزت را ثبت کردی؟',next,
      const NotificationDetails(android:AndroidNotificationDetails('daily','یادآوری روزانه'),
        iOS:DarwinNotificationDetails()),
      androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents:DateTimeComponents.time);
  }
  Future<void> cancel()=>plugin.cancel(1);
}

String money(num n)=>NumberFormat.decimalPattern('en_US').format(n);
String dateLabel(String iso) {
  final d=DateTime.parse(iso); final j=Jalali.fromDateTime(d);
  return '${j.formatter.yyyy}/${j.formatter.mm}/${j.formatter.dd}  |  ${DateFormat('yyyy/MM/dd').format(d)}';
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
  int tab=0,version=0;
  void refresh()=>setState(()=>version++);
  @override Widget build(BuildContext context) {
    final pages=[
      Dashboard(key:ValueKey('home$version'),changed:refresh,add:()=>expenseDialog(context,refresh)),
      TransactionsPage(key:ValueKey('transactions$version'),changed:refresh),
      DebtsPage(key:ValueKey('debts$version'),changed:refresh),
      SettingsPage(key:ValueKey('settings$version')),
    ];
    return Scaffold(
      body:SafeArea(child:IndexedStack(index:tab,children:pages)),
      floatingActionButton:tab<2?FloatingActionButton(backgroundColor:accent,foregroundColor:Colors.white,
        onPressed:()=>expenseDialog(context,refresh),child:const Icon(Icons.add)):null,
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),
        destinations:const[
          NavigationDestination(icon:Icon(Icons.home_outlined),label:'خانه'),
          NavigationDestination(icon:Icon(Icons.receipt_long_outlined),label:'تراکنش‌ها'),
          NavigationDestination(icon:Icon(Icons.account_balance_wallet_outlined),label:'بدهی‌ها'),
          NavigationDestination(icon:Icon(Icons.settings_outlined),label:'تنظیمات')]));
  }
}

class Dashboard extends StatelessWidget {
  final VoidCallback changed,add;
  const Dashboard({super.key,required this.changed,required this.add});
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(
    future:AppDb.instance.expenses(),builder:(context,snap){
      final rows=snap.data??[]; final now=DateTime.now();
      final today=rows.where((e){final d=DateTime.parse(e['created_at']);return d.year==now.year&&d.month==now.month&&d.day==now.day;}).toList();
      final month=rows.where((e){final d=DateTime.parse(e['created_at']);return d.year==now.year&&d.month==now.month;}).toList();
      final sum=(List<Map<String,dynamic>> a)=>a.fold<int>(0,(s,e)=>s+(e['amount'] as int));
      return ListView(padding:const EdgeInsets.fromLTRB(18,18,18,100),children:[
        Row(children:[const Expanded(child:Text('دخل‌وخرج',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800,color:ink))),IconButton(onPressed:add,icon:const Icon(Icons.add_circle,color:accent,size:30))]),
        const Text('مدیریت ساده پولت، هر روز',style:TextStyle(color:Colors.black54)),
        const SizedBox(height:20),
        Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF273B75),Color(0xFF596DE5)]),borderRadius:BorderRadius.circular(24)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('مجموع هزینه‌های این ماه',style:TextStyle(color:Colors.white70)),
            const SizedBox(height:8),Text('${money(sum(month))} تومان',style:const TextStyle(color:Colors.white,fontSize:27,fontWeight:FontWeight.bold)),
            const SizedBox(height:18),const Divider(color:Colors.white24),
            Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('هزینه امروز',style:TextStyle(color:Colors.white70)),Text('${money(sum(today))} تومان',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))])
          ])),
        const SizedBox(height:22),const Text('نمای کلی',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:10),Row(children:[
          Expanded(child:statBox('تراکنش امروز','${today.length}',Icons.receipt_long)),
          const SizedBox(width:10),Expanded(child:statBox('تراکنش ماه','${month.length}',Icons.calendar_month))]),
        const SizedBox(height:22),const Text('آخرین هزینه‌ها',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        if(rows.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Center(child:Text('هنوز هزینه‌ای ثبت نکردی. دکمه + را بزن.'))),
        ...rows.take(5).map((e)=>ExpenseTile(item:e,deleted:()async{await AppDb.instance.deleteExpense(e['id']);changed();}))
      ]);
    });
  Widget statBox(String t,String v,IconData i)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(i,color:accent),const SizedBox(height:10),Text(v,style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),Text(t,style:const TextStyle(color:Colors.black54,fontSize:12))]));
}

class ExpenseTile extends StatelessWidget {
  final Map<String,dynamic> item; final VoidCallback deleted;
  const ExpenseTile({super.key,required this.item,required this.deleted});
  @override Widget build(BuildContext context)=>Card(child:ListTile(
    leading:const CircleAvatar(backgroundColor:Color(0xFFEEF0FF),child:Icon(Icons.payments_outlined,color:accent)),
    title:Text(item['category'],style:const TextStyle(fontWeight:FontWeight.w600)),
    subtitle:Text('${item['note']}\n${dateLabel(item['created_at'])}',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:Colors.black54)),
    isThreeLine:true,trailing:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      Text(money(item['amount']),style:const TextStyle(fontWeight:FontWeight.bold,color:ink)),
      InkWell(onTap:()async{final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('حذف هزینه؟'),actions:[
        TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('انصراف')),
        TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حذف'))]));if(ok==true)deleted();},child:const Icon(Icons.delete_outline,color:Colors.redAccent,size:20))
    ])));
}

Future<void> expenseDialog(BuildContext context,VoidCallback changed) async {
  final amount=TextEditingController(),note=TextEditingController(); final cats=await AppDb.instance.allCategories();
  var category=cats.first;
  if(!context.mounted)return;
  await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(
    title:const Text('ثبت هزینه'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مبلغ (تومان)',prefixIcon:Icon(Icons.payments))),
      const SizedBox(height:12),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'دسته‌بندی'),items:cats.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>set(()=>category=v??category)),
      const SizedBox(height:12),TextField(controller:note,decoration:const InputDecoration(labelText:'یادداشت اختیاری'))])),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('لغو')),
      FilledButton(onPressed:()async{final n=int.tryParse(amount.text.replaceAll(',','').replaceAll('٬','').trim());if(n==null||n<=0)return;await AppDb.instance.addExpense(n,category,note.text.trim());if(ctx.mounted)Navigator.pop(ctx);changed();},child:const Text('ذخیره'))])));
}

class TransactionsPage extends StatelessWidget {
  final VoidCallback changed; const TransactionsPage({super.key,required this.changed});
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:AppDb.instance.expenses(),builder:(context,s)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('تراکنش‌ها',style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:ink)),
    if((s.data??[]).isEmpty)const Padding(padding:EdgeInsets.all(30),child:Center(child:Text('تراکنشی ثبت نشده است.'))),
    ...(s.data??[]).map((e)=>ExpenseTile(item:e,deleted:()async{await AppDb.instance.deleteExpense(e['id']);changed();}))
  ]));
}

class DebtsPage extends StatefulWidget {
  final VoidCallback changed; const DebtsPage({super.key,required this.changed});
  @override State<DebtsPage> createState()=>_DebtsPageState();
}
class _DebtsPageState extends State<DebtsPage> {
  Future<void> addDebt() async {
    final person=TextEditingController(),amount=TextEditingController(),note=TextEditingController();var kind='payable';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(
      title:const Text('ثبت بدهی یا طلب'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:person,decoration:const InputDecoration(labelText:'نام شخص')),
        const SizedBox(height:10),DropdownButtonFormField(value:kind,items:const[
          DropdownMenuItem(value:'payable',child:Text('من بدهکارم')),
          DropdownMenuItem(value:'receivable',child:Text('از من طلب دارد'))],onChanged:(v)=>set(()=>kind=v??kind)),
        const SizedBox(height:10),TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مبلغ (تومان)')),
        const SizedBox(height:10),TextField(controller:note,decoration:const InputDecoration(labelText:'توضیحات'))]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('لغو')),FilledButton(onPressed:()async{
        final n=int.tryParse(amount.text.replaceAll(',','').trim());if(person.text.trim().isEmpty||n==null||n<=0)return;
        await AppDb.instance.addDebt(person.text,kind,n,note.text);if(ctx.mounted)Navigator.pop(ctx);setState((){});widget.changed();
      },child:const Text('ذخیره'))])));
  }
  Future<void> settle(Map<String,dynamic> debt,int remaining) async {
    final c=TextEditingController(text:'$remaining');
    await showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('ثبت تسویه'),content:TextField(controller:c,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مبلغ تسویه')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('لغو')),FilledButton(onPressed:()async{
        final n=int.tryParse(c.text.trim());if(n==null||n<=0||n>remaining)return;await AppDb.instance.settle(debt['id'],n);if(ctx.mounted)Navigator.pop(ctx);setState((){});widget.changed();
      },child:const Text('ثبت'))]));
  }
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:AppDb.instance.debts(),builder:(context,s)=>ListView(padding:const EdgeInsets.all(18),children:[
    Row(children:[const Expanded(child:Text('بدهی و طلب',style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:ink))),IconButton(onPressed:addDebt,icon:const Icon(Icons.add_circle,color:accent,size:30))]),
    const Text('مانده هر شخص پس از تسویه‌های ثبت‌شده',style:TextStyle(color:Colors.black54)),
    if((s.data??[]).isEmpty)const Padding(padding:EdgeInsets.all(28),child:Center(child:Text('هنوز موردی ثبت نکردی.'))),
    ...(s.data??[]).map((e)=>FutureBuilder<int>(future:AppDb.instance.paid(e['id']),builder:(context,p){
      final rem=(e['amount'] as int)-(p.data??0);if(rem<=0)return const SizedBox.shrink();
      return Card(child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(e['person'],style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),Text(e['kind']=='payable'?'من بدهکارم':'طلب دارم',style:TextStyle(color:e['kind']=='payable'?Colors.red:Colors.green))]),
        const SizedBox(height:6),Text('مانده: ${money(rem)} تومان',style:const TextStyle(fontWeight:FontWeight.bold)),
        if((e['note'] as String).isNotEmpty)Text(e['note']),
        Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>settle(e,rem),icon:const Icon(Icons.check_circle_outline),label:const Text('ثبت تسویه')))
      ])));
    }))
  ]));
}

class SettingsPage extends StatefulWidget { const SettingsPage({super.key}); @override State<SettingsPage> createState()=>_SettingsPageState(); }
class _SettingsPageState extends State<SettingsPage> {
  bool reminder=false;
  Future<void> exportCsv() async {
    final rows=await AppDb.instance.expenses();final b=StringBuffer('id,amount,category,note,created_at\n');
    for(final e in rows){b.writeln('${e['id']},${e['amount']},"${(e['category'] as String).replaceAll('"','""')}","${(e['note'] as String).replaceAll('"','""')}",${e['created_at']}');}
    final dir=await getTemporaryDirectory();final file=File(p.join(dir.path,'expenses.csv'));
    await file.writeAsString('\uFEFF${b.toString()}');await Share.shareXFiles([XFile(file.path)],text:'خروجی هزینه‌ها');
  }
  Future<void> addCategory() async {
    final c=TextEditingController();await showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('دسته‌بندی جدید'),
      content:TextField(controller:c,decoration:const InputDecoration(labelText:'نام دسته‌بندی')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('لغو')),FilledButton(onPressed:()async{if(c.text.trim().isNotEmpty)await AppDb.instance.addCategory(c.text.trim());if(ctx.mounted)Navigator.pop(ctx);},child:const Text('ذخیره'))]));
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('تنظیمات',style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:ink)),
    const SizedBox(height:14),Card(child:Column(children:[
      ListTile(leading:const Icon(Icons.notifications_active_outlined,color:accent),title:const Text('یادآوری روزانه'),subtitle:const Text('هر روز ساعت ۲۰:۰۰'),trailing:Switch(value:reminder,onChanged:(v)async{if(v){await ReminderService.instance.schedule();}else{await ReminderService.instance.cancel();}setState(()=>reminder=v);})),
      const Divider(height:1),ListTile(leading:const Icon(Icons.category_outlined,color:accent),title:const Text('افزودن دسته‌بندی'),trailing:const Icon(Icons.chevron_left),onTap:addCategory),
      const Divider(height:1),ListTile(leading:const Icon(Icons.file_download_outlined,color:accent),title:const Text('خروجی CSV هزینه‌ها'),subtitle:const Text('قابل باز کردن در Excel'),trailing:const Icon(Icons.chevron_left),onTap:exportCsv)
    ])),
    const SizedBox(height:16),const Text('اطلاعات روی همین دستگاه ذخیره می‌شوند. در این نسخه حساب کاربری و همگام‌سازی ابری وجود ندارد.',style:TextStyle(color:Colors.black54,height:1.6)),
    const SizedBox(height:12),const Text('نسخه ۱.۰.۰',style:TextStyle(color:Colors.black38))
  ]);
}
