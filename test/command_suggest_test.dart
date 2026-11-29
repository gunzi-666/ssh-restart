import 'package:flutter_test/flutter_test.dart';
import 'package:ssh_restart/models/session_config.dart';
import 'package:ssh_restart/services/command_suggest.dart';

void main() {
  test('解析 bash / zsh / fish 历史，最新在前并去重', () {
    const text = 'ls -l\n'
        '#1700000000\n'
        'df -h\n'
        ": 1700000001:0;docker ps\n"
        "- cmd: systemctl status nginx\n"
        '  when: 1700000002\n'
        " export CLICOLOR=1; alias ls='ls --color=auto'; printf '%s%s' '<<SSHR' 'x>>'\n"
        'ls -l\n';
    expect(parseShellHistory(text),
        ['ls -l', 'systemctl status nginx', 'docker ps', 'df -h']);
  });

  test('以输入开头的排在前面，同档按服务器、快捷命令、本地历史排序', () {
    final r = suggestCommands(
      'ls',
      server: ['cat ls.txt', 'ls -al'],
      quick: [QuickCommand(name: '列目录', command: 'ls -lh'), QuickCommand(command: 'ls -al')],
      local: ['lsblk', 'ls'],
    );
    expect(r.map((e) => e.command), ['ls -al', 'ls -lh', 'lsblk', 'cat ls.txt']);
    expect(r[1].source, SuggestSource.quick);
    expect(r[1].label, '列目录');
  });

  test('快捷命令名称也参与匹配', () {
    final r = suggestCommands('重启',
        server: const [], quick: [QuickCommand(name: '重启 nginx', command: 'nginx -s reload')], local: const []);
    expect(r.single.command, 'nginx -s reload');
  });
}
