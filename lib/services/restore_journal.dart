import 'dart:io';

const portableRestoreJournalName='level_me_restore_pending.json';

Future<bool> hasPendingPortableRestore(Directory directory) async=>
 (await FileSystemEntity.type('${directory.path}/$portableRestoreJournalName',followLinks:false))!=FileSystemEntityType.notFound;

Future<void> requireNoPendingPortableRestore(Directory directory) async{
 if(await hasPendingPortableRestore(directory))throw StateError('Portable restore pending; resume restore before accessing saves');
}
