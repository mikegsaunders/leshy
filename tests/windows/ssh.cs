using System;
using System.Diagnostics;
using System.IO;
using System.Text;

static class Ssh {
    static Stream output = Console.OpenStandardOutput();

    static void Send(byte kind, byte[] body) {
        byte[] head = { kind, (byte)(body.Length >> 24), (byte)(body.Length >> 16), (byte)(body.Length >> 8), (byte)body.Length };
        output.Write(head, 0, 5);
        output.Write(body, 0, body.Length);
        output.Flush();
    }

    static byte[] Take(Stream input, int count) {
        byte[] bytes = new byte[count];
        for (int at = 0; at < count;) {
            int got = input.Read(bytes, at, count - at);
            if (got <= 0) Environment.Exit(0);
            at += got;
        }
        return bytes;
    }

    static void Become(string program, string words) {
        ProcessStartInfo start = new ProcessStartInfo(program, words);
        start.UseShellExecute = false;
        start.WorkingDirectory = Environment.GetEnvironmentVariable("STAND_IN_HOME");
        using (Process one = Process.Start(start)) {
            one.WaitForExit();
            Environment.Exit(one.ExitCode);
        }
    }

    static void Main(string[] words) {
        string log = Environment.GetEnvironmentVariable("STAND_IN_LOG");
        File.AppendAllText(log + ".asked", string.Join(" ", words) + "\n");
        string git = Environment.GetEnvironmentVariable("ProgramFiles") + "\\Git\\usr\\";
        string last = words[words.Length - 1];
        if (Array.IndexOf(words, "-s") >= 0 && Array.IndexOf(words, "hostile") >= 0) Become("python.exe", "\"" + Environment.GetEnvironmentVariable("STAND_IN_HOSTILE") + "\"");
        if (Array.IndexOf(words, "-s") >= 0) Become(git + "lib\\ssh\\sftp-server.exe", "");
        if (last.StartsWith("cd -- ")) Become(git + "bin\\bash.exe", "-c \"export PATH=/usr/bin; " + last.Replace("\"", "\\\"") + "\"");
        byte[] hello = Encoding.UTF8.GetBytes("\x01leshy 6\n");
        output.Write(hello, 0, hello.Length);
        output.Flush();
        Stream input = Console.OpenStandardInput();
        while (true) {
            byte[] head = Take(input, 5);
            byte[] body = Take(input, head[1] << 24 | head[2] << 16 | head[3] << 8 | head[4]);
            string text = Encoding.UTF8.GetString(body);
            if (head[0] == 1) {
                File.AppendAllText(log, text);
                Send(1, body);
            } else if (text.StartsWith("{\"create\"")) {
                Send(0, Encoding.UTF8.GetBytes("{\"opened\":{\"session\":7}}"));
            } else if (text.StartsWith("{\"follow\"")) {
                Send(2, Encoding.UTF8.GetBytes("\x1b[32mhello from another machine\x1b[0m  \u2713 \u256d\u2500\u256e\r\n$ "));
            }
        }
    }
}
