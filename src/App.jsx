import { BrowserRouter as Router, Routes, Route } from 'react-router-dom';
import { useState, useEffect } from 'react';
import { supabase } from './lib/supabase';
import LandingPage from './pages/LandingPage';
import Login from './pages/Login';
import Register from './pages/Register';
import UserDashboard from './pages/dashboards/UserDashboard';
import RecyclerDashboard from './pages/dashboards/RecyclerDashboard';
import TechnicianDashboard from './pages/dashboards/TechnicianDashboard';
import EducatorDashboard from './pages/dashboards/EducatorDashboard';
import AdminDashboard from './pages/dashboards/AdminDashboard';
import Marketplace from './pages/Marketplace';
import ProductDetail from './pages/marketplace/ProductDetail';
import SellItem from './pages/marketplace/SellItem';
import Orders from './pages/marketplace/Orders';
import Profile from './pages/Profile';
import VoiceAssistant from './components/VoiceAssistant';

function App() {
  const [dbStatus, setDbStatus] = useState('checking');

  useEffect(() => {
    async function checkDbConnection() {
      try {
        // A simple query to check if the database is awake
        const { error } = await supabase.from('profiles').select('id').limit(1);
        if (error && error.message.includes('Failed to fetch')) {
          setDbStatus('sleeping');
        } else {
          setDbStatus('active');
        }
      } catch (err) {
        setDbStatus('sleeping');
      }
    }
    checkDbConnection();
  }, []);

  if (dbStatus === 'sleeping') {
    return (
      <div className="flex flex-col items-center justify-center min-h-screen bg-gray-50 p-6 text-center">
        <div className="bg-white p-8 rounded-xl shadow-lg max-w-lg border border-gray-100">
          <div className="text-5xl mb-4">😴</div>
          <h2 className="text-2xl font-bold text-gray-800 mb-4">Database is Sleeping</h2>
          <p className="text-gray-600 mb-6 leading-relaxed">
            Welcome to the ExoWaste portfolio project! To conserve resources, the free-tier database automatically pauses when inactive.
          </p>
          <p className="text-gray-600 mb-6">
            Please contact the developer for a live demonstration, or view the source code to explore the project.
          </p>
          <div className="flex gap-4 justify-center">
            <a 
              href="https://github.com/Hafiz-alt" 
              target="_blank" 
              rel="noopener noreferrer"
              className="bg-green-600 text-white px-6 py-2 rounded-lg font-medium hover:bg-green-700 transition-colors"
            >
              Visit GitHub
            </a>
          </div>
        </div>
      </div>
    );
  }

  // Still show blank/loading briefly until check is done (or could just render children)
  if (dbStatus === 'checking') {
    return (
      <div className="flex items-center justify-center min-h-screen bg-gray-50">
        <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-green-600"></div>
      </div>
    );
  }

  return (
    <Router basename={import.meta.env.BASE_URL}>
      <Routes>
        <Route path="/" element={<LandingPage />} />
        <Route path="/login" element={<Login />} />
        <Route path="/register" element={<Register />} />
        <Route path="/dashboard/user" element={<UserDashboard />} />
        <Route path="/dashboard/recycler" element={<RecyclerDashboard />} />
        <Route path="/dashboard/technician" element={<TechnicianDashboard />} />
        <Route path="/dashboard/educator" element={<EducatorDashboard />} />
        <Route path="/dashboard/admin" element={<AdminDashboard />} />
        <Route path="/marketplace" element={<Marketplace />} />
        <Route path="/marketplace/orders" element={<Orders />} />
        <Route path="/marketplace/:id" element={<ProductDetail />} />
        <Route path="/marketplace/sell" element={<SellItem />} />
        <Route path="/profile" element={<Profile />} />
      </Routes>
      <VoiceAssistant />
    </Router>
  );
}

export default App;