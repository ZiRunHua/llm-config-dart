import 'package:llm_config/llm_config.dart';
import 'package:notes_assistant/notes_assistant.dart';
import 'package:notes_assistant/sample_registry.dart';

void main() {
  var app = NotesAssistant(createNotesRegistry());
  const translation = 'notes.translate';
  const privateNote = 'diary';
  const otherNote = 'draft';

  void show(String note, String purpose) {
    try {
      final target = app.resolve(note, purpose);
      print(
          '$note / $purpose → ${target.provider.name} / ${target.model.apiModelId}');
    } on ConfigException catch (error) {
      print('$note / $purpose → ${error.issue}。请重新选择模型或清除笔记选择。');
    }
  }

  for (final purpose in app.registry.defaults.keys) {
    show(otherNote, purpose);
  }
  final local = app.registry.inspectProviderImpact('device').models.single.ref;
  app.select(privateNote, local);
  show(privateNote, translation);

  final saved = app.save();
  app = NotesAssistant.restore(
    registryJson: saved.registryJson,
    selectionsJson: saved.selectionsJson,
  );
  print('重启后将默认翻译改为工作账号');
  app.setDefault(translation, app.registry.resolve('notes.summary').model.ref);
  show(otherNote, translation);
  show(privateNote, translation);

  final impact = app.registry.inspectModelImpact(local);
  print('删除本机模型将解除默认绑定 ${impact.purposes.join('、')}，'
      '需要重新选择的笔记有 ${app.notesUsing(local).join('、')}。');
  app.deleteModel(local);
  show(privateNote, translation);

  print('用户主动清除这篇笔记的选择');
  app.clearSelection(privateNote);
  show(privateNote, translation);
}
