// Only one part of the application may use the encryption keys and the session
// at a time: the open application, or a job run while it is closed. Using them
// twice at once would break the conversations and end the session.
import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

const _app = 'gudvib.app';
const _job = 'gudvib.job';

/// Whoever does not answer within this is gone.
const _silence = Duration(seconds: 5);

/// Work asked of the open application. False while messages still wait.
Future<bool> Function()? deliverFromApp;

/// Called by the application before it reads anything. A job at work is asked
/// to stop, and waited for.
Future<void> claimForApp({
  Duration patience = const Duration(seconds: 40),
}) async {
  final port = ReceivePort();
  IsolateNameServer.removePortNameMapping(_app);
  IsolateNameServer.registerPortWithName(port.sendPort, _app);
  port.listen((message) async {
    if (message case [final SendPort reply, final String what]) {
      reply.send(true);
      if (what != 'deliver') return;
      var done = false;
      try {
        done = await deliverFromApp?.call() ?? false;
      } on Exception {
        // Tried again later.
      }
      reply.send(done);
    }
  });
  final end = DateTime.now().add(patience);
  while (DateTime.now().isBefore(end)) {
    final job = IsolateNameServer.lookupPortByName(_job);
    if (job == null) return;
    if (await _ask(job, 'stop') == null) {
      IsolateNameServer.removePortNameMapping(_job);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// Runs [work] unless the application is there to do it itself. [work] is told
/// when it must stop. False if something remains to be done.
Future<bool> runAsJob(
  Future<bool> Function(bool Function() mustStop) work,
) async {
  final app = IsolateNameServer.lookupPortByName(_app);
  if (app != null) {
    final done = await _ask(app, 'deliver');
    if (done != null) return done;
    IsolateNameServer.removePortNameMapping(_app);
  }
  final port = ReceivePort();
  var stop = false;
  port.listen((message) {
    if (message case [final SendPort reply, final String what]) {
      if (what == 'stop') stop = true;
      reply.send(true);
    }
  });
  try {
    if (!IsolateNameServer.registerPortWithName(port.sendPort, _job)) {
      final other = IsolateNameServer.lookupPortByName(_job);
      if (other != null && await _ask(other, 'ping') != null) return false;
      IsolateNameServer.removePortNameMapping(_job);
      if (!IsolateNameServer.registerPortWithName(port.sendPort, _job)) {
        return false;
      }
    }
    // The application may have opened in between: it comes first.
    if (IsolateNameServer.lookupPortByName(_app) != null) return false;
    return await work(() => stop);
  } finally {
    if (IsolateNameServer.lookupPortByName(_job) == port.sendPort) {
      IsolateNameServer.removePortNameMapping(_job);
    }
    port.close();
  }
}

/// Null if nobody answers. For `deliver`, what the work gave.
Future<bool?> _ask(SendPort to, String what) async {
  final reply = ReceivePort();
  final answers = StreamIterator<Object?>(reply);
  try {
    to.send([reply.sendPort, what]);
    if (!await answers.moveNext().timeout(_silence)) return null;
    if (what != 'deliver') return true;
    try {
      await answers.moveNext().timeout(const Duration(minutes: 1));
    } on TimeoutException {
      return false;
    }
    return answers.current == true;
  } on TimeoutException {
    return null;
  } finally {
    reply.close();
  }
}
