import importlib.util
from pathlib import Path
from unittest.mock import Mock, patch


def load_module():
    path = Path(__file__).resolve().parents[2] / 'quicksettings' / 'record_control.py'
    spec = importlib.util.spec_from_file_location('quasar_record_control', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_only_owned_recorder_is_stopped(tmp_path):
    module = load_module()
    proc = Mock(pid=12345)
    proc.poll.return_value = None
    with patch.object(module, 'PIDFILE', tmp_path / 'pid.json'), \
         patch.object(module.Path, 'home', return_value=tmp_path), \
         patch.object(module.subprocess, 'Popen', return_value=proc), \
         patch.object(module.time, 'sleep'), \
         patch.object(module, 'process_start', return_value='987'), \
         patch.object(module.os, 'kill') as kill:
        assert module.run('start')['recording'] is True
        assert module.run('status')['recording'] is True
        module.run('stop')
        kill.assert_called_once_with(12345, module.signal.SIGINT)
        with patch.object(module, 'process_start', return_value='different'):
            assert module.run('status')['recording'] is False
            module.run('stop')
            assert kill.call_count == 1


def test_failed_start_is_not_reported_as_recording(tmp_path):
    module = load_module()
    proc = Mock(pid=111)
    proc.poll.return_value = 1
    with patch.object(module, 'PIDFILE', tmp_path / 'pid.json'), \
         patch.object(module.Path, 'home', return_value=tmp_path), \
         patch.object(module.subprocess, 'Popen', return_value=proc), \
         patch.object(module.time, 'sleep'):
        try:
            module.run('start')
            assert False, 'failed recorder should raise'
        except RuntimeError:
            assert module.run('status')['recording'] is False
