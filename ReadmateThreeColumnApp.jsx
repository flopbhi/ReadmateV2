import React, { useState } from 'react';

const ReadmateThreeColumnApp = () => {
  const [documents, setDocuments] = useState([
    { id: 1, name: 'Document 1.pdf', size: '2.3 MB' },
    { id: 2, name: 'Research Paper.docx', size: '1.8 MB' },
    { id: 3, name: 'Meeting Notes.txt', size: '0.5 MB' },
  ]);
  const [aiInput, setAiInput] = useState('');
  const [aiMessages, setAiMessages] = useState([]);
  const [showDeleteConfirm, setShowDeleteConfirm] = useState(null);

  const handleFileUpload = (event) => {
    const file = event.target.files[0];
    if (file) {
      const newDoc = {
        id: Date.now(),
        name: file.name,
        size: (file.size / (1024 * 1024)).toFixed(1) + ' MB'
      };
      setDocuments([...documents, newDoc]);
    }
  };

  const handleDeleteDocument = (id) => {
    setDocuments(documents.filter(doc => doc.id !== id));
    setShowDeleteConfirm(null);
  };

  const handleAiSubmit = (e) => {
    e.preventDefault();
    if (aiInput.trim()) {
      setAiMessages([...aiMessages, { type: 'user', message: aiInput }]);
      setAiInput('');
      // Simulate AI response
      setTimeout(() => {
        setAiMessages(prev => [...prev, { 
          type: 'ai', 
          message: 'I can help you analyze your document. What specific information are you looking for?' 
        }]);
      }, 1000);
    }
  };

  return (
    <div className="min-h-screen bg-gray-900 flex">
      
      {/* Library Section - Left Sidebar */}
      <div className="w-1/3 bg-gray-800 border-r-2 border-green-500 flex flex-col">
        {/* Fixed Add Button */}
        <div className="p-4 border-b border-gray-700">
          <label className="inline-flex items-center px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg cursor-pointer transition-colors duration-200 font-medium shadow-lg">
            <svg className="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            Add Document
            <input type="file" className="hidden" onChange={handleFileUpload} accept=".pdf,.doc,.docx,.txt" />
          </label>
        </div>

        {/* Header */}
        <div className="p-4 border-b border-gray-700">
          <div className="flex items-center mb-2">
            <div className="w-3 h-3 bg-green-500 rounded-full mr-3"></div>
            <h2 className="text-xl font-semibold text-white">Library</h2>
          </div>
          <p className="text-gray-400 text-sm">Your document collection</p>
        </div>

        {/* Document List */}
        <div className="flex-1 overflow-y-auto">
          {documents.length === 0 ? (
            <div className="p-4 text-center text-gray-400">
              <svg className="w-12 h-12 mx-auto mb-3 opacity-50" fill="currentColor" viewBox="0 0 20 20">
                <path fillRule="evenodd" d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4z" clipRule="evenodd" />
              </svg>
              <p>No documents yet</p>
              <p className="text-sm">Add your first document above</p>
            </div>
          ) : (
            <div className="p-2">
              {documents.map((doc) => (
                <div
                  key={doc.id}
                  className="group relative bg-gray-700 hover:bg-gray-650 rounded-lg p-3 mb-2 transition-all duration-200"
                  onMouseLeave={() => setShowDeleteConfirm(null)}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center">
                        <svg className="w-5 h-5 text-green-400 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                          <path fillRule="evenodd" d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4zm2 6a1 1 0 011-1h6a1 1 0 110 2H7a1 1 0 01-1-1zm1 3a1 1 0 100 2h6a1 1 0 100-2H7z" clipRule="evenodd" />
                        </svg>
                        <div className="min-w-0">
                          <p className="text-white font-medium truncate">{doc.name}</p>
                          <p className="text-gray-400 text-xs">{doc.size}</p>
                        </div>
                      </div>
                    </div>
                    
                    {/* Delete Button - Appears on Hover */}
                    <div className="opacity-0 group-hover:opacity-100 transition-opacity duration-200">
                      {showDeleteConfirm === doc.id ? (
                        <div className="flex items-center space-x-2">
                          <button
                            onClick={() => handleDeleteDocument(doc.id)}
                            className="px-2 py-1 bg-red-600 hover:bg-red-700 text-white text-xs rounded transition-colors"
                          >
                            Confirm
                          </button>
                          <button
                            onClick={() => setShowDeleteConfirm(null)}
                            className="px-2 py-1 bg-gray-600 hover:bg-gray-500 text-white text-xs rounded transition-colors"
                          >
                            Cancel
                          </button>
                        </div>
                      ) : (
                        <button
                          onClick={() => setShowDeleteConfirm(doc.id)}
                          className="p-1 text-gray-400 hover:text-red-400 transition-colors duration-200"
                          title="Delete document"
                        >
                          <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
                          </svg>
                        </button>
                      )}
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Scanner Section - Center */}
      <div className="w-1/3 bg-gray-800 border-r-2 border-blue-500 flex flex-col">
        {/* Header */}
        <div className="p-4 border-b border-gray-700">
          <div className="flex items-center mb-2">
            <div className="w-3 h-3 bg-blue-500 rounded-full mr-3"></div>
            <h2 className="text-xl font-semibold text-white">Scanner</h2>
          </div>
          <p className="text-gray-400 text-sm">Capture and scan documents</p>
        </div>

        {/* Scanner Content */}
        <div className="flex-1 p-4 flex flex-col">
          {/* Scanner Viewfinder */}
          <div className="flex-1 bg-gray-700 rounded-xl border-2 border-dashed border-blue-400 flex items-center justify-center mb-4">
            <div className="text-center">
              <div className="relative mb-4">
                <svg className="w-20 h-20 mx-auto text-blue-400 opacity-60" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M3 9a2 2 0 012-2h.93a2 2 0 001.664-.89l.812-1.22A2 2 0 0110.07 4h3.86a2 2 0 011.664.89l.812 1.22A2 2 0 0018.07 7H19a2 2 0 012 2v9a2 2 0 01-2 2H5a2 2 0 01-2-2V9z" />
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M15 13a3 3 0 11-6 0 3 3 0 016 0z" />
                </svg>
                {/* Viewfinder corners */}
                <div className="absolute inset-0 flex items-center justify-center">
                  <div className="relative w-16 h-16 border-2 border-blue-400 rounded">
                    <div className="absolute -top-1 -left-1 w-3 h-3 border-t-2 border-l-2 border-blue-400"></div>
                    <div className="absolute -top-1 -right-1 w-3 h-3 border-t-2 border-r-2 border-blue-400"></div>
                    <div className="absolute -bottom-1 -left-1 w-3 h-3 border-b-2 border-l-2 border-blue-400"></div>
                    <div className="absolute -bottom-1 -right-1 w-3 h-3 border-b-2 border-r-2 border-blue-400"></div>
                  </div>
                </div>
              </div>
              <p className="text-blue-400 font-medium mb-1">Ready to Scan</p>
              <p className="text-gray-400 text-sm">Position document in viewfinder</p>
            </div>
          </div>

          {/* Scanner Controls */}
          <div className="flex space-x-3">
            <button className="flex-1 bg-blue-600 hover:bg-blue-700 text-white px-4 py-3 rounded-lg transition-colors duration-200 font-medium flex items-center justify-center shadow-lg">
              <svg className="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M3 9a2 2 0 012-2h.93a2 2 0 001.664-.89l.812-1.22A2 2 0 0110.07 4h3.86a2 2 0 011.664.89l.812 1.22A2 2 0 0118.07 7H19a2 2 0 012 2v9a2 2 0 01-2 2H5a2 2 0 01-2-2V9z" />
              </svg>
              Scan
            </button>
            <button className="flex-1 bg-gray-600 hover:bg-gray-500 text-white px-4 py-3 rounded-lg transition-colors duration-200 font-medium flex items-center justify-center shadow-lg">
              <svg className="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12" />
              </svg>
              Upload
            </button>
          </div>
        </div>
      </div>

      {/* AI Assistant Section - Right Sidebar */}
      <div className="w-1/3 bg-gray-800 border-r-2 border-purple-500 flex flex-col">
        {/* Header */}
        <div className="p-4 border-b border-gray-700">
          <div className="flex items-center mb-2">
            <div className="w-3 h-3 bg-purple-500 rounded-full mr-3"></div>
            <h2 className="text-xl font-semibold text-white">AI Assistant</h2>
          </div>
          <p className="text-gray-400 text-sm">Ask questions about your documents</p>
        </div>

        {/* Chat Area */}
        <div className="flex-1 p-4 flex flex-col">
          <div className="flex-1 bg-gray-700 rounded-xl p-4 mb-4 overflow-y-auto">
            {aiMessages.length === 0 ? (
              <div className="flex items-center justify-center h-full text-center">
                <div>
                  <svg className="w-16 h-16 mx-auto mb-4 text-purple-400 opacity-60" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.5} d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-4.03 8-9 8a9.863 9.863 0 01-4.255-.949L3 20l1.395-3.72C3.512 15.042 3 13.574 3 12c0-4.418 4.03-8 9-8s9 3.582 9 8z" />
                  </svg>
                  <p className="text-purple-400 font-medium mb-1">Start a Conversation</p>
                  <p className="text-gray-400 text-sm">Ask me anything about your documents</p>
                </div>
              </div>
            ) : (
              <div className="space-y-4">
                {aiMessages.map((msg, index) => (
                  <div key={index} className={`flex ${msg.type === 'user' ? 'justify-end' : 'justify-start'}`}>
                    <div className={`max-w-xs lg:max-w-md px-4 py-2 rounded-lg shadow ${
                      msg.type === 'user' 
                        ? 'bg-purple-600 text-white' 
                        : 'bg-gray-600 text-gray-100'
                    }`}>
                      <p className="text-sm">{msg.message}</p>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* Input Area */}
          <form onSubmit={handleAiSubmit} className="flex space-x-3">
            <input
              type="text"
              value={aiInput}
              onChange={(e) => setAiInput(e.target.value)}
              placeholder="Ask about your documents..."
              className="flex-1 bg-gray-700 text-white px-4 py-3 rounded-lg border border-gray-600 focus:border-purple-500 focus:outline-none transition-colors duration-200 placeholder-gray-400"
            />
            <button
              type="submit"
              disabled={!aiInput.trim()}
              className="bg-purple-600 hover:bg-purple-700 disabled:bg-gray-600 disabled:cursor-not-allowed text-white px-4 py-3 rounded-lg transition-colors duration-200 shadow-lg"
            >
              <svg className="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 19l9 2-9-18-9 18 9-2zm0 0v-8" />
              </svg>
            </button>
          </form>
        </div>
      </div>
    </div>
  );
};

export default ReadmateThreeColumnApp;
