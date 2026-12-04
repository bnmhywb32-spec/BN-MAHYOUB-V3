import 'package:flutter/material.dart';
import 'runtime.dart' as runtime;
import 'lab.dart' as lab;
import 'organization.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const V3App());
}
class V3App extends StatelessWidget {
  const V3App({super.key});
  @override
  Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,
    title:'بن مهيوب V3',
    theme:ThemeData(useMaterial3:true, colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFFE30613)),
      scaffoldBackgroundColor:const Color(0xFFF4F5F7),
      appBarTheme:const AppBarTheme(backgroundColor:Color(0xFF111111),foregroundColor:Colors.white)),
    home:const Directionality(textDirection:TextDirection.rtl,child:OrganizationHome()),
  );
}
class OrganizationHome extends StatefulWidget {
  const OrganizationHome({super.key});
  @override
  State<OrganizationHome> createState()=>_OrganizationHomeState();
}
class _OrganizationHomeState extends State<OrganizationHome> {
  OrgStore? store;
  List<Record> companies=[],branches=[],warehouses=[],members=[];
  String? company,actor,error;
  bool busy=true,owner=true;
  int tab=0;
  @override
  void initState(){super.initState();initialize();}
  Future<void> initialize() async {
    try {
      final s=await OrgStore.open(runtime.factory(),'v3_organization_lab_002.db');
      if(!mounted){await s.close();return;}
      store=s;
      companies=await s.companies();
      if(companies.isNotEmpty) await select(companies.first['id'] as String);
    } catch(_){error='تعذر فتح قاعدة البيانات';}
    finally {if(mounted)setState(()=>busy=false);}
  }
  @override
  void dispose(){store?.close();super.dispose();}
  Future<void> select(String id) async {
    final a=await store!.ownerFor(id);
    final b=await store!.branches(id,a);
    final w=await store!.warehouses(id,a);
    final m=await store!.members(id,a);
    if(!mounted)return;
    setState((){company=id;actor=a;owner=true;branches=b;warehouses=w;members=m;tab=0;});
  }
  Future<void> refresh() async {
    final c=company!,a=actor!;
    final b=await store!.branches(c,a);
    final w=await store!.warehouses(c,a);
    final m=owner?await store!.members(c,a):<Record>[];
    if(mounted)setState((){branches=b;warehouses=w;members=m;});
  }
  String message(Object e)=>e is OrgError?switch(e.code){
    'DUPLICATE'=>'الاسم موجود مسبقًا في هذا النطاق',
    'INVALID_NAME'=>'أدخل اسمًا صالحًا',
    'INVALID_BRANCH'=>'الفرع لا يتبع المنشأة',
    'DENIED'=>'ليس لديك صلاحية لهذه العملية',
    _=>'تعذر تنفيذ العملية',
  }:'تعذر حفظ البيانات';
  Future<void> action(Future<void> Function() work) async {
    if(busy)return;
    setState((){busy=true;error=null;});
    try{await work();}catch(e){if(mounted)setState(()=>error=message(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> add(String kind) async {
    if(busy)return;
    final name=TextEditingController();
    String detail=kind=='company'?'تجزئة':kind=='member'?'operator':branches.isNotEmpty?branches.first['id'] as String:'';
    final result=await showDialog<(String,String)>(context:context,builder:(context)=>Directionality(textDirection:TextDirection.rtl,child:StatefulBuilder(builder:(context,update)=>AlertDialog(
      title:Text(switch(kind){'company'=>'إنشاء منشأة','branch'=>'إضافة فرع','warehouse'=>'إضافة مستودع',_=>'إضافة مستخدم تجريبي'}),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,maxLength:100,autofocus:true,decoration:const InputDecoration(labelText:'الاسم')),
        if(kind=='company') DropdownButtonFormField<String>(value:detail,decoration:const InputDecoration(labelText:'النشاط'),items:['تجزئة','جملة','خدمات','مختلط'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>update(()=>detail=v!)),
        if(kind=='warehouse') DropdownButtonFormField<String>(value:detail,decoration:const InputDecoration(labelText:'الفرع'),items:branches.map((e)=>DropdownMenuItem(value:e['id'] as String,child:Text(e['name'] as String))).toList(),onChanged:(v)=>update(()=>detail=v!)),
        if(kind=='member') DropdownButtonFormField<String>(value:detail,decoration:const InputDecoration(labelText:'الدور التجريبي'),items:const [DropdownMenuItem(value:'operator',child:Text('موظف')),DropdownMenuItem(value:'viewer',child:Text('قارئ'))],onChanged:(v)=>update(()=>detail=v!)),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(context,(name.text,detail)),child:const Text('حفظ'))],
    ))));
    name.dispose();
    if(result==null||!mounted)return;
    await action(()async{
      final(n,d)=result;
      switch(kind){
        case 'company':final id=await store!.createCompany(n,d);companies=await store!.companies();await select(id);break;
        case 'branch':await store!.addBranch(company!,actor!,n);await refresh();break;
        case 'warehouse':await store!.addWarehouse(company!,actor!,d,n);await refresh();break;
        case 'member':await store!.addMember(company!,actor!,n,d);await refresh();break;
      }
    });
  }
  String roleName(Object? role)=>switch(role){'owner'=>'مالك','operator'=>'موظف',_=>'قارئ'};
  Widget item(Record r,IconData icon,String subtitle)=>Card(child:ListTile(leading:Icon(icon,color:const Color(0xFFE30613)),title:Text(r['name'] as String),subtitle:subtitle.isEmpty?null:Text(subtitle)));
  Widget section(String title,String kind,List<Record> rows,IconData icon,String Function(Record) subtitle,{bool canAdd=true})=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(children:[Expanded(child:Text(title,style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold))),if(owner&&canAdd) TextButton.icon(onPressed:busy?null:()=>add(kind),icon:const Icon(Icons.add),label:const Text('إضافة'))]),
    if(rows.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:24),child:Text('لا توجد سجلات بعد')),
    ...rows.map((r)=>item(r,icon,subtitle(r))),
  ]);
  Widget summary(String label,int count,IconData icon,int target)=>Expanded(child:Card(child:InkWell(onTap:()=>setState(()=>tab=target),child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Icon(icon,color:const Color(0xFFE30613)),const SizedBox(height:8),Text('$count',style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),Text(label)])))));
  @override
  Widget build(BuildContext context){
    final c=company==null?null:companies.where((e)=>e['id']==company).firstOrNull;
    return Scaffold(appBar:AppBar(title:const Text('بن مهيوب | V3'),actions:[IconButton(tooltip:'مختبر البيع السابق',icon:const Icon(Icons.science_outlined),onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>Directionality(textDirection:TextDirection.rtl,child:lab.PreviewHome(run:lab.runLocalProof)))))]),
      body:SafeArea(child:store==null?Center(child:busy?const CircularProgressIndicator():Text(error??'تعذر التشغيل')):ListView(padding:const EdgeInsets.all(16),children:[
        const Text('0.0.2 • مختبر تأسيس المنشأة',style:TextStyle(fontWeight:FontWeight.bold)),
        const Text('بيانات تجريبية فقط. الأدوار محاكاة محلية وليست تسجيل دخول آمنًا.'),
        if(busy)const LinearProgressIndicator(),
        if(error!=null)Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(error!,style:const TextStyle(color:Colors.red)))),
        if(company==null)...[
          const SizedBox(height:32),const Icon(Icons.business_outlined,size:64,color:Color(0xFFE30613)),
          const Center(child:Text('ابدأ بإنشاء منشأتك',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold))),
          const SizedBox(height:16),FilledButton.icon(onPressed:busy?null:()=>add('company'),icon:const Icon(Icons.add),label:const Text('إنشاء منشأة')),
        ]else...[
          const SizedBox(height:12),
          Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if(owner)DropdownButtonFormField<String>(value:company,isExpanded:true,decoration:const InputDecoration(labelText:'المنشأة النشطة'),items:companies.map((r)=>DropdownMenuItem(value:r['id'] as String,child:Text(r['name'] as String))).toList(),onChanged:busy?null:(v)=>action(()=>select(v!)))
            else Text(c?['name'] as String? ?? ''),
            Text('النشاط: ${c?['activity']??''}'),
            if(owner)TextButton.icon(onPressed:busy?null:()=>add('company'),icon:const Icon(Icons.add),label:const Text('منشأة أخرى')),
            if(!owner)OutlinedButton(onPressed:busy?null:()=>action(()=>select(company!)),child:const Text('العودة إلى المالك التجريبي')),
          ]))),
          const SizedBox(height:8),
          if(tab==0)...[
            Row(children:[summary('الفروع',branches.length,Icons.storefront,1),summary('المستودعات',warehouses.length,Icons.warehouse_outlined,2)]),
            if(owner)Card(child:ListTile(leading:const Icon(Icons.people_outline),title:const Text('المستخدمون والأدوار'),trailing:Text('${members.length}'),onTap:()=>setState(()=>tab=3))),
            const Card(child:ListTile(leading:Icon(Icons.shield_outlined),title:Text('حماية النطاق المحلي'),subtitle:Text('المنشأة تحدد نطاق القراءة والكتابة، والمالك وحده ينشئ الفروع والمستودعات والمستخدمين.'))),
          ],
          if(tab==1)section('الفروع','branch',branches,Icons.storefront,(_)=>''),
          if(tab==2)...[
            if(branches.isEmpty)const Text('أضف فرعًا أولًا'),
            section('المستودعات','warehouse',warehouses,Icons.warehouse_outlined,(r)=>r['branch_name'] as String,canAdd:branches.isNotEmpty),
          ],
          if(tab==3&&owner)...[
            section('المستخدمون','member',members,Icons.person_outline,(r)=>roleName(r['role'])),
            const Text('تجربة صلاحيات مستخدم:'),
            ...members.where((r)=>r['role']!='owner').map((r)=>OutlinedButton(onPressed:busy?null:()=>action(()async{
              setState((){actor=r['id'] as String;owner=false;tab=0;});await refresh();
            }),child:Text('محاكاة ${r['name']}'))),
          ],
        ],
      ])),
      bottomNavigationBar:company==null?null:NavigationBar(selectedIndex:tab,onDestinationSelected:busy?null:(i){if(i!=3||owner)setState(()=>tab=i);},destinations:[
        const NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'الرئيسية'),
        const NavigationDestination(icon:Icon(Icons.storefront),label:'الفروع'),
        const NavigationDestination(icon:Icon(Icons.warehouse_outlined),label:'المستودعات'),
        NavigationDestination(icon:const Icon(Icons.people_outline),label:'المستخدمون',enabled:owner),
      ]),
    );
  }
}
