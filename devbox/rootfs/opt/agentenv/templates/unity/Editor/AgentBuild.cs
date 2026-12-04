// AgentBuild.cs - build headless (batchmode) usado pelo `unity-build` do agentenv.
// Copiado para Assets/Editor/ do projeto se ainda não existir.
// Gera APK com ARM64 (celulares) + x86_64 (emulador do agentenv).
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;

public static class AgentBuild
{
    public static void BuildAndroid()
    {
        string path = GetArg("-customBuildPath") ?? "Builds/Android/app.apk";
        Directory.CreateDirectory(Path.GetDirectoryName(path));

        PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64 | AndroidArchitecture.X86_64;
        EditorUserBuildSettings.buildAppBundle = false;

        string[] scenes = EditorBuildSettings.scenes.Where(s => s.enabled).Select(s => s.path).ToArray();
        if (scenes.Length == 0)
        {
            // sem cenas configuradas: usa todas as cenas em Assets/
            scenes = AssetDatabase.FindAssets("t:Scene", new[] { "Assets" })
                .Select(AssetDatabase.GUIDToAssetPath).ToArray();
        }
        Debug.Log($"[AgentBuild] cenas: {string.Join(", ", scenes)}");

        BuildReport report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
        {
            scenes = scenes,
            locationPathName = path,
            target = BuildTarget.Android,
            options = BuildOptions.None,
        });

        BuildSummary s = report.summary;
        Debug.Log($"[AgentBuild] resultado: {s.result}, erros: {s.totalErrors}, tamanho: {s.totalSize} bytes, saída: {path}");
        if (s.result != BuildResult.Succeeded)
        {
            EditorApplication.Exit(1);
        }
    }

    private static string GetArg(string name)
    {
        string[] args = Environment.GetCommandLineArgs();
        int i = Array.IndexOf(args, name);
        return i >= 0 && i + 1 < args.Length ? args[i + 1] : null;
    }
}
