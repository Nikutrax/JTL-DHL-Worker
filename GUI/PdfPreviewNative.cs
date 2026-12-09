// SPDX-License-Identifier: GPL-3.0-only
// First-page preview using the Windows Runtime PDF engine; no printing or network access.
using System;
using System.Globalization;
using System.IO;
using System.Threading;
using Windows.Foundation;
using Windows.Data.Pdf;
using Windows.Storage;
using Windows.Storage.Streams;

internal static class PdfPreviewNative
{
    // Poll native WinRT operations directly, avoiding the SDK-only Task projection
    // and its asynchronous COM callbacks during .NET process shutdown.
    private static void WaitForCompletion(IAsyncInfo operation)
    {
        while (operation.Status == AsyncStatus.Started)
            Thread.Sleep(10);
        if (operation.Status != AsyncStatus.Completed)
            throw new InvalidOperationException("Windows PDF operation failed: " +
                operation.Status.ToString() + " " + operation.ErrorCode);
    }

    private static T Complete<T>(IAsyncOperation<T> operation)
    {
        try
        {
            WaitForCompletion(operation);
            return operation.GetResults();
        }
        finally
        {
            if (operation.Status != AsyncStatus.Started)
                operation.Close();
        }
    }

    private static void Complete(IAsyncAction operation)
    {
        try
        {
            WaitForCompletion(operation);
            operation.GetResults();
        }
        finally
        {
            if (operation.Status != AsyncStatus.Started)
                operation.Close();
        }
    }

    [MTAThread]
    private static int Main(string[] args)
    {
        if (args.Length != 2)
        {
            Console.Error.WriteLine("Expected input PDF and new output PNG.");
            return 2;
        }
        try
        {
            string input = Path.GetFullPath(args[0]);
            string output = Path.GetFullPath(args[1]);
            if (!File.Exists(input) || File.Exists(output))
                throw new IOException("Input missing or output already exists.");
            StorageFile file = Complete<StorageFile>(StorageFile.GetFileFromPathAsync(input));
            PdfDocument document = Complete<PdfDocument>(PdfDocument.LoadFromFileAsync(file));
            if (document.PageCount == 0)
                throw new InvalidDataException("PDF contains no pages.");
            double width, height;
            byte[] image;
            using (PdfPage page = document.GetPage(0))
            using (InMemoryRandomAccessStream stream = new InMemoryRandomAccessStream())
            {
                width = page.Size.Width;
                height = page.Size.Height;
                if (width <= 0 || height <= 0)
                    throw new InvalidDataException("Invalid PDF page size.");
                PdfPageRenderOptions options = new PdfPageRenderOptions();
                options.DestinationWidth = 1400;
                // Limit extremely tall previews, retaining their true page dimensions.
                if (height / width > 4)
                {
                    options.DestinationWidth = 0;
                    options.DestinationHeight = 5600;
                }
                Complete(page.RenderToStreamAsync(stream, options));
                if (stream.Size < 8 || stream.Size > 67108864)
                    throw new InvalidDataException("Invalid rendered image size.");
                uint count = checked((uint)stream.Size);
                using (DataReader reader = new DataReader(stream.GetInputStreamAt(0)))
                {
                    uint loaded = Complete<uint>(reader.LoadAsync(count));
                    if (loaded != count)
                        throw new EndOfStreamException("Incomplete rendered image.");
                    image = new byte[checked((int)count)];
                    reader.ReadBytes(image);
                }
            }
            using (FileStream destination = new FileStream(output, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                destination.Write(image, 0, image.Length);
            Console.WriteLine(width.ToString("R", CultureInfo.InvariantCulture) + ";" + height.ToString("R", CultureInfo.InvariantCulture));
            return 0;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(ex.ToString());
            return 1;
        }
    }
}
