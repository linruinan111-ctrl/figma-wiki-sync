if (!('CodexWiki.WindowsCredential' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security;

namespace CodexWiki
{
    public static class WindowsCredential
    {
        private const uint Generic = 1;
        private const uint PersistOnThisComputer = 2;
        private const int NotFound = 1168;

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct Credential
        {
            public uint Flags;
            public uint Type;
            public string TargetName;
            public string Comment;
            public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
            public uint BlobSize;
            public IntPtr Blob;
            public uint Persist;
            public uint AttributeCount;
            public IntPtr Attributes;
            public string TargetAlias;
            public string UserName;
        }

        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        private static extern bool CredReadW(string target, uint type, uint flags, out IntPtr credential);

        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        private static extern bool CredWriteW(ref Credential credential, uint flags);

        [DllImport("advapi32.dll", ExactSpelling = true)]
        private static extern void CredFree(IntPtr credential);

        public static SecureString Read(string target)
        {
            IntPtr pointer;
            if (!CredReadW(target, Generic, 0, out pointer))
            {
                int error = Marshal.GetLastWin32Error();
                if (error == NotFound)
                    return null;
                throw new Win32Exception(error);
            }

            try
            {
                var credential = (Credential)Marshal.PtrToStructure(pointer, typeof(Credential));
                if (credential.BlobSize == 0 || credential.Blob == IntPtr.Zero ||
                    credential.BlobSize % sizeof(char) != 0)
                    throw new InvalidOperationException("The stored PAT is empty or invalid.");

                var secret = new SecureString();
                for (int offset = 0; offset < credential.BlobSize; offset += sizeof(char))
                {
                    secret.AppendChar(unchecked((char)Marshal.ReadInt16(credential.Blob, offset)));
                    Marshal.WriteInt16(credential.Blob, offset, 0);
                }
                secret.MakeReadOnly();
                return secret;
            }
            finally
            {
                CredFree(pointer);
            }
        }

        public static void Write(string target, SecureString secret)
        {
            if (secret == null || secret.Length == 0)
                throw new ArgumentException("A PAT is required.");

            IntPtr blob = Marshal.SecureStringToGlobalAllocUnicode(secret);
            try
            {
                var credential = new Credential
                {
                    Type = Generic,
                    TargetName = target,
                    UserName = "Confluence PAT",
                    Comment = "Confluence publishing credential for " + target,
                    Blob = blob,
                    BlobSize = (uint)(secret.Length * sizeof(char)),
                    Persist = PersistOnThisComputer
                };
                if (!CredWriteW(ref credential, 0))
                    throw new Win32Exception(Marshal.GetLastWin32Error());
            }
            finally
            {
                Marshal.ZeroFreeGlobalAllocUnicode(blob);
            }
        }
    }
}
'@
}
