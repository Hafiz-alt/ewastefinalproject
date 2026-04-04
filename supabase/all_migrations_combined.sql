/*
  # Create profiles table

  1. New Tables
    - `profiles`
      - `id` (uuid, primary key, references auth.users)
      - `full_name` (text)
      - `role` (text)
      - `email` (text)
      - `created_at` (timestamp with time zone)
      - `updated_at` (timestamp with time zone)

  2. Security
    - Enable RLS on `profiles` table
    - Add policies for authenticated users to:
      - Read their own profile
      - Update their own profile
*/

-- Create profiles table
CREATE TABLE IF NOT EXISTS profiles (
  id uuid PRIMARY KEY REFERENCES auth.users ON DELETE CASCADE,
  full_name text,
  role text NOT NULL CHECK (role IN ('user', 'recycler', 'technician', 'educator', 'admin')),
  email text UNIQUE NOT NULL,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Enable RLS
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Create policies
CREATE POLICY "Users can view own profile"
  ON profiles
  FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

CREATE POLICY "Users can update own profile"
  ON profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Create function to handle updated_at
CREATE OR REPLACE FUNCTION handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger for updated_at
CREATE TRIGGER set_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();
/*
  # Fix profiles table policies

  1. Changes
    - Add INSERT policy for authenticated users
    - Modify existing policies to be more permissive during registration
    - Add policy for public profile reads

  2. Security
    - Maintain RLS while allowing necessary operations
    - Ensure users can only modify their own data
*/

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view own profile" ON profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON profiles;

-- Create new policies
CREATE POLICY "Enable read access for authenticated users"
  ON profiles
  FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Enable insert for authenticated users"
  ON profiles
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Enable update for users based on id"
  ON profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Add policy for registration
CREATE POLICY "Enable insert for registration"
  ON profiles
  FOR INSERT
  TO anon
  WITH CHECK (true);
/*
  # Create pickup requests table

  1. New Tables
    - `pickup_requests`
      - `id` (uuid, primary key)
      - `user_id` (uuid, references profiles)
      - `items` (text)
      - `quantity` (integer)
      - `address` (text)
      - `status` (text)
      - `notes` (text)
      - `created_at` (timestamp)
      - `updated_at` (timestamp)

  2. Security
    - Enable RLS
    - Add policies for users to manage their requests
    - Add policies for recyclers to view and update requests
*/

CREATE TABLE IF NOT EXISTS pickup_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) NOT NULL,
  items text NOT NULL,
  quantity integer NOT NULL,
  address text NOT NULL,
  status text NOT NULL CHECK (status IN ('pending', 'accepted', 'completed', 'cancelled')),
  notes text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE pickup_requests ENABLE ROW LEVEL SECURITY;

-- Users can view their own requests
CREATE POLICY "Users can view own requests"
  ON pickup_requests
  FOR SELECT
  TO authenticated
  USING (
    auth.uid() = user_id OR
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'recycler'
    )
  );

-- Users can create requests
CREATE POLICY "Users can create requests"
  ON pickup_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

-- Users can update their own requests
CREATE POLICY "Users can update own requests"
  ON pickup_requests
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Recyclers can update any request
CREATE POLICY "Recyclers can update requests"
  ON pickup_requests
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'recycler'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'recycler'
    )
  );

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER set_pickup_requests_updated_at
  BEFORE UPDATE ON pickup_requests
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();
/*
  # Create educational content table

  1. New Tables
    - `educational_content`
      - `id` (uuid, primary key)
      - `author_id` (uuid, references profiles)
      - `title` (text)
      - `content` (text)
      - `resources` (jsonb)
      - `created_at` (timestamp)
      - `updated_at` (timestamp)

  2. Security
    - Enable RLS
    - Add policies for educators to create and manage content
    - Add policies for all users to view content
*/

CREATE TABLE IF NOT EXISTS educational_content (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id uuid REFERENCES profiles(id) NOT NULL,
  title text NOT NULL,
  content text NOT NULL,
  resources jsonb,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE educational_content ENABLE ROW LEVEL SECURITY;

-- Everyone can view educational content
CREATE POLICY "Anyone can view educational content"
  ON educational_content
  FOR SELECT
  TO authenticated
  USING (true);

-- Only educators can create content
CREATE POLICY "Educators can create content"
  ON educational_content
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'educator'
    )
  );

-- Educators can update their own content
CREATE POLICY "Educators can update own content"
  ON educational_content
  FOR UPDATE
  TO authenticated
  USING (
    author_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'educator'
    )
  )
  WITH CHECK (
    author_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'educator'
    )
  );

-- Create trigger for updated_at
CREATE TRIGGER set_educational_content_updated_at
  BEFORE UPDATE ON educational_content
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();
/*
  # Add user information to pickup requests

  1. Changes
    - Add user_name and user_email columns to pickup_requests table
    - Add indexes for better query performance
  
  2. Security
    - Maintain existing RLS policies
*/

-- Add new columns
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'pickup_requests' AND column_name = 'user_name'
  ) THEN
    ALTER TABLE pickup_requests ADD COLUMN user_name text;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'pickup_requests' AND column_name = 'user_email'
  ) THEN
    ALTER TABLE pickup_requests ADD COLUMN user_email text;
  END IF;
END $$;

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_pickup_requests_user_email ON pickup_requests(user_email);
CREATE INDEX IF NOT EXISTS idx_pickup_requests_status ON pickup_requests(status);
/*
  # Marketplace Implementation

  1. New Tables
    - `products`
      - `id` (uuid, primary key)
      - `seller_id` (uuid, references profiles)
      - `title` (text)
      - `description` (text)
      - `price` (numeric)
      - `condition` (text)
      - `category` (text)
      - `images` (jsonb array of image URLs)
      - `status` (text: available, sold, reserved)
      - `created_at` (timestamp)
      - `updated_at` (timestamp)
    
    - `orders`
      - `id` (uuid, primary key)
      - `buyer_id` (uuid, references profiles)
      - `product_id` (uuid, references products)
      - `status` (text: pending, paid, shipped, completed, cancelled)
      - `shipping_address` (text)
      - `created_at` (timestamp)
      - `updated_at` (timestamp)

  2. Security
    - Enable RLS on both tables
    - Add policies for sellers and buyers
*/

-- Products table
CREATE TABLE IF NOT EXISTS products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id uuid REFERENCES profiles(id) NOT NULL,
  title text NOT NULL,
  description text NOT NULL,
  price numeric NOT NULL CHECK (price >= 0),
  condition text NOT NULL CHECK (condition IN ('like_new', 'good', 'fair')),
  category text NOT NULL,
  images jsonb NOT NULL DEFAULT '[]'::jsonb,
  status text NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'sold', 'reserved')),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Orders table
CREATE TABLE IF NOT EXISTS orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id uuid REFERENCES profiles(id) NOT NULL,
  product_id uuid REFERENCES products(id) NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'shipped', 'completed', 'cancelled')),
  shipping_address text NOT NULL,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Enable RLS
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

-- Products policies
CREATE POLICY "Anyone can view available products"
  ON products
  FOR SELECT
  TO authenticated
  USING (status = 'available' OR seller_id = auth.uid());

CREATE POLICY "Users can create products"
  ON products
  FOR INSERT
  TO authenticated
  WITH CHECK (
    seller_id = auth.uid() AND
    (
      EXISTS (
        SELECT 1 FROM profiles
        WHERE profiles.id = auth.uid()
        AND (profiles.role = 'recycler' OR profiles.role = 'technician')
      )
    )
  );

CREATE POLICY "Sellers can update own products"
  ON products
  FOR UPDATE
  TO authenticated
  USING (seller_id = auth.uid())
  WITH CHECK (seller_id = auth.uid());

-- Orders policies
CREATE POLICY "Users can view own orders"
  ON orders
  FOR SELECT
  TO authenticated
  USING (
    buyer_id = auth.uid() OR
    EXISTS (
      SELECT 1 FROM products
      WHERE products.id = product_id
      AND products.seller_id = auth.uid()
    )
  );

CREATE POLICY "Users can create orders"
  ON orders
  FOR INSERT
  TO authenticated
  WITH CHECK (buyer_id = auth.uid());

CREATE POLICY "Users can update own orders"
  ON orders
  FOR UPDATE
  TO authenticated
  USING (
    buyer_id = auth.uid() OR
    EXISTS (
      SELECT 1 FROM products
      WHERE products.id = product_id
      AND products.seller_id = auth.uid()
    )
  )
  WITH CHECK (
    buyer_id = auth.uid() OR
    EXISTS (
      SELECT 1 FROM products
      WHERE products.id = product_id
      AND products.seller_id = auth.uid()
    )
  );

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_products_seller ON products(seller_id);
CREATE INDEX IF NOT EXISTS idx_products_status ON products(status);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category);
CREATE INDEX IF NOT EXISTS idx_orders_buyer ON orders(buyer_id);
CREATE INDEX IF NOT EXISTS idx_orders_product ON orders(product_id);

-- Add trigger for updated_at
CREATE TRIGGER set_products_updated_at
  BEFORE UPDATE ON products
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER set_orders_updated_at
  BEFORE UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();
/*
  # Rewards System Implementation

  1. New Tables
    - `rewards` - Stores available rewards that users can redeem
      - `id` (uuid, primary key)
      - `title` (text)
      - `description` (text)
      - `points_required` (integer)
      - `discount_percentage` (integer)
      - `is_active` (boolean)
      - `created_at` (timestamptz)
      - `updated_at` (timestamptz)
    
    - `user_rewards` - Tracks rewards redeemed by users
      - `id` (uuid, primary key)
      - `user_id` (uuid, references profiles)
      - `reward_id` (uuid, references rewards)
      - `redeemed_at` (timestamptz)
      - `code` (text, unique redemption code)
      - `is_used` (boolean)
      - `used_at` (timestamptz)
      - `created_at` (timestamptz)
      - `updated_at` (timestamptz)
  
  2. Updates to Existing Tables
    - Add `points` column to `profiles` table
    
  3. Security
    - Enable RLS on new tables
    - Add policies for authenticated users
*/

-- Add points column to profiles if it doesn't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'profiles' AND column_name = 'points'
  ) THEN
    ALTER TABLE profiles ADD COLUMN points integer DEFAULT 0;
  END IF;
END $$;

-- Create rewards table
CREATE TABLE IF NOT EXISTS rewards (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text NOT NULL,
  points_required integer NOT NULL CHECK (points_required > 0),
  discount_percentage integer NOT NULL CHECK (discount_percentage > 0 AND discount_percentage <= 100),
  is_active boolean DEFAULT true,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Create user_rewards table
CREATE TABLE IF NOT EXISTS user_rewards (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) NOT NULL,
  reward_id uuid REFERENCES rewards(id) NOT NULL,
  redeemed_at timestamptz DEFAULT now(),
  code text UNIQUE NOT NULL,
  is_used boolean DEFAULT false,
  used_at timestamptz,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Enable RLS
ALTER TABLE rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_rewards ENABLE ROW LEVEL SECURITY;

-- Create policies for rewards
CREATE POLICY "Anyone can view active rewards"
  ON rewards
  FOR SELECT
  TO authenticated
  USING (is_active = true);

-- Create policies for user_rewards
CREATE POLICY "Users can view own rewards"
  ON user_rewards
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users can insert own rewards"
  ON user_rewards
  FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update own rewards"
  ON user_rewards
  FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Create triggers for updated_at
CREATE TRIGGER set_rewards_updated_at
  BEFORE UPDATE ON rewards
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER set_user_rewards_updated_at
  BEFORE UPDATE ON user_rewards
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();

-- Insert some initial rewards
INSERT INTO rewards (title, description, points_required, discount_percentage)
VALUES 
  ('10% Discount', 'Get 10% off your next marketplace purchase', 100, 10),
  ('25% Discount', 'Get 25% off your next marketplace purchase', 250, 25),
  ('50% Discount', 'Get 50% off your next marketplace purchase', 500, 50),
  ('Free Pickup', 'Get a free e-waste pickup service', 150, 100);
/*
  # Points Management Functions

  1. New Functions
    - `increment_points` - Function to safely increment points
    - `add_points` - Stored procedure to add points to a user
    - `deduct_points` - Stored procedure to deduct points from a user
*/

-- Function to safely increment points
CREATE OR REPLACE FUNCTION increment_points(row_id uuid, amount int)
RETURNS int AS $$
DECLARE
  current_points int;
BEGIN
  SELECT points INTO current_points FROM profiles WHERE id = row_id;
  RETURN COALESCE(current_points, 0) + amount;
END;
$$ LANGUAGE plpgsql;

-- Stored procedure to add points to a user
CREATE OR REPLACE FUNCTION add_points(user_id uuid, points_to_add int)
RETURNS void AS $$
BEGIN
  UPDATE profiles
  SET points = COALESCE(points, 0) + points_to_add
  WHERE id = user_id;
END;
$$ LANGUAGE plpgsql;

-- Stored procedure to deduct points from a user
CREATE OR REPLACE FUNCTION deduct_points(user_id uuid, points_to_deduct int)
RETURNS void AS $$
DECLARE
  current_points int;
BEGIN
  -- Get current points
  SELECT points INTO current_points FROM profiles WHERE id = user_id;
  
  -- Check if user has enough points
  IF COALESCE(current_points, 0) < points_to_deduct THEN
    RAISE EXCEPTION 'Not enough points';
  END IF;
  
  -- Deduct points
  UPDATE profiles
  SET points = current_points - points_to_deduct
  WHERE id = user_id;
END;
$$ LANGUAGE plpgsql;

-- Add pickups column to profiles if it doesn't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'profiles' AND column_name = 'pickups'
  ) THEN
    ALTER TABLE profiles ADD COLUMN pickups integer DEFAULT 0;
  END IF;
END $$;

-- Function to increment pickups count when a pickup is completed
CREATE OR REPLACE FUNCTION increment_pickups()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
    UPDATE profiles
    SET pickups = COALESCE(pickups, 0) + 1
    WHERE id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to increment pickups
CREATE TRIGGER increment_pickups_trigger
AFTER UPDATE ON pickup_requests
FOR EACH ROW
EXECUTE FUNCTION increment_pickups();
/*
  # Fix product policies for marketplace

  1. Changes
    - Update product policies to allow all authenticated users to create products
    - Remove role restriction for product creation
    - Ensure proper RLS for product management
  
  2. Security
    - Maintain seller_id validation to ensure users can only create products as themselves
    - Keep existing policies for viewing and updating products
*/

-- Drop the existing policy that restricts product creation to recyclers and technicians
DROP POLICY IF EXISTS "Users can create products" ON products;

-- Create a new policy that allows any authenticated user to create products
CREATE POLICY "Any authenticated user can create products"
  ON products
  FOR INSERT
  TO authenticated
  WITH CHECK (seller_id = auth.uid());
/*
  # Fix images constraint in products table

  1. Changes
    - Modify the images column in products table to allow NULL values
    - This allows users to create listings without uploading images
  
  2. Security
    - No security changes, just a constraint modification
*/

-- Alter the products table to make the images column nullable
ALTER TABLE products 
ALTER COLUMN images DROP NOT NULL;
/*
  # Create repair requests system

  1. New Tables
    - `repair_requests`
      - `id` (uuid, primary key)
      - `user_id` (uuid, references profiles)
      - `technician_id` (uuid, references profiles, nullable)
      - `device_type` (text)
      - `issue_description` (text)
      - `status` (text)
      - `estimated_cost` (numeric, nullable)
      - `address` (text)
      - `images` (jsonb)
      - `notes` (text, nullable)
      - `created_at` (timestamptz)
      - `updated_at` (timestamptz)
    - `repair_updates`
      - `id` (uuid, primary key)
      - `repair_id` (uuid, references repair_requests)
      - `author_id` (uuid, references profiles)
      - `message` (text)
      - `created_at` (timestamptz)
  2. Security
    - Enable RLS on both tables
    - Add policies for users and technicians
*/

-- Create repair_requests table
CREATE TABLE IF NOT EXISTS repair_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) NOT NULL,
  technician_id uuid REFERENCES profiles(id),
  device_type text NOT NULL,
  issue_description text NOT NULL,
  status text NOT NULL CHECK (status IN ('pending', 'assigned', 'diagnosing', 'repairing', 'completed', 'cancelled')),
  estimated_cost numeric,
  address text NOT NULL,
  images jsonb DEFAULT '[]'::jsonb,
  notes text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Create repair_updates table for communication
CREATE TABLE IF NOT EXISTS repair_updates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  repair_id uuid REFERENCES repair_requests(id) NOT NULL,
  author_id uuid REFERENCES profiles(id) NOT NULL,
  message text NOT NULL,
  created_at timestamptz DEFAULT now()
);

-- Enable RLS
ALTER TABLE repair_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE repair_updates ENABLE ROW LEVEL SECURITY;

-- Policies for repair_requests

-- Users can view their own requests
CREATE POLICY "Users can view own repair requests"
  ON repair_requests
  FOR SELECT
  TO authenticated
  USING (
    user_id = auth.uid() OR
    technician_id = auth.uid() OR
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'technician'
    )
  );

-- Users can create repair requests
CREATE POLICY "Users can create repair requests"
  ON repair_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- Users can update their own requests if not assigned
CREATE POLICY "Users can update own repair requests"
  ON repair_requests
  FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid() AND status = 'pending')
  WITH CHECK (user_id = auth.uid() AND status = 'pending');

-- Technicians can update any request assigned to them
CREATE POLICY "Technicians can update assigned repair requests"
  ON repair_requests
  FOR UPDATE
  TO authenticated
  USING (
    technician_id = auth.uid() OR
    (
      EXISTS (
        SELECT 1 FROM profiles
        WHERE profiles.id = auth.uid()
        AND profiles.role = 'technician'
      ) AND status = 'pending'
    )
  )
  WITH CHECK (
    technician_id = auth.uid() OR
    (
      EXISTS (
        SELECT 1 FROM profiles
        WHERE profiles.id = auth.uid()
        AND profiles.role = 'technician'
      ) AND status = 'pending'
    )
  );

-- Policies for repair_updates

-- Users can view updates for their own repairs
CREATE POLICY "Users can view updates for their repairs"
  ON repair_updates
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM repair_requests
      WHERE repair_requests.id = repair_id
      AND (repair_requests.user_id = auth.uid() OR repair_requests.technician_id = auth.uid())
    ) OR
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.role = 'technician'
    )
  );

-- Users and technicians can create updates for their repairs
CREATE POLICY "Users and technicians can create updates"
  ON repair_updates
  FOR INSERT
  TO authenticated
  WITH CHECK (
    author_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM repair_requests
      WHERE repair_requests.id = repair_id
      AND (repair_requests.user_id = auth.uid() OR repair_requests.technician_id = auth.uid())
    )
  );

-- Create triggers for updated_at
CREATE TRIGGER set_repair_requests_updated_at
  BEFORE UPDATE ON repair_requests
  FOR EACH ROW
  EXECUTE FUNCTION handle_updated_at();

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_repair_requests_user_id ON repair_requests(user_id);
CREATE INDEX IF NOT EXISTS idx_repair_requests_technician_id ON repair_requests(technician_id);
CREATE INDEX IF NOT EXISTS idx_repair_requests_status ON repair_requests(status);
CREATE INDEX IF NOT EXISTS idx_repair_updates_repair_id ON repair_updates(repair_id);
/*
  # Add user information to repair requests

  1. Changes
    - Add user_name and user_email columns to repair_requests table
    - Add indexes for better performance
  2. Security
    - No changes to RLS policies
*/

-- Add new columns to repair_requests if they don't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'repair_requests' AND column_name = 'user_name'
  ) THEN
    ALTER TABLE repair_requests ADD COLUMN user_name text;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'repair_requests' AND column_name = 'user_email'
  ) THEN
    ALTER TABLE repair_requests ADD COLUMN user_email text;
  END IF;
END $$;

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_repair_requests_user_name ON repair_requests(user_name);
CREATE INDEX IF NOT EXISTS idx_repair_requests_user_email ON repair_requests(user_email);
/*
  # Repair Module Update

  1. New Columns
    - Add `device_model` column to repair_requests table
    - Add `preferred_date` column to repair_requests table
    - Add `estimated_completion` column to repair_requests table

  2. Indexes
    - Add index on device_model for better search performance
*/

-- Add new columns to repair_requests if they don't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'repair_requests' AND column_name = 'device_model'
  ) THEN
    ALTER TABLE repair_requests ADD COLUMN device_model text;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'repair_requests' AND column_name = 'preferred_date'
  ) THEN
    ALTER TABLE repair_requests ADD COLUMN preferred_date date;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'repair_requests' AND column_name = 'estimated_completion'
  ) THEN
    ALTER TABLE repair_requests ADD COLUMN estimated_completion date;
  END IF;
END $$;

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_repair_requests_device_model ON repair_requests(device_model);
CREATE INDEX IF NOT EXISTS idx_repair_requests_preferred_date ON repair_requests(preferred_date);
CREATE INDEX IF NOT EXISTS idx_repair_requests_estimated_completion ON repair_requests(estimated_completion);
/*
  # Add profile fields

  1. Changes
    - Add phone and address fields to profiles table
    - Add indexes for better performance
*/

-- Add new columns to profiles if they don't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'profiles' AND column_name = 'phone'
  ) THEN
    ALTER TABLE profiles ADD COLUMN phone text;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'profiles' AND column_name = 'address'
  ) THEN
    ALTER TABLE profiles ADD COLUMN address text;
  END IF;
END $$;

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_phone ON profiles(phone);
CREATE INDEX IF NOT EXISTS idx_profiles_address ON profiles(address);
/*
  # Create notifications table

  1. New Tables
    - `notifications`
      - `id` (uuid, primary key)
      - `user_id` (uuid, references profiles)
      - `title` (text)
      - `message` (text)
      - `type` (text)
      - `read` (boolean)
      - `data` (jsonb)
      - `created_at` (timestamp)
  2. Security
    - Enable RLS on `notifications` table
    - Add policy for users to read their own notifications
*/

-- Create notifications table
CREATE TABLE IF NOT EXISTS notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) NOT NULL,
  title text NOT NULL,
  message text NOT NULL,
  type text NOT NULL CHECK (type IN ('success', 'error', 'info', 'message', 'system')),
  read boolean DEFAULT false,
  data jsonb,
  created_at timestamptz DEFAULT now()
);

-- Enable RLS
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

-- Create policies
CREATE POLICY "Users can view own notifications"
  ON notifications
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users can update own notifications"
  ON notifications
  FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_read ON notifications(read);
CREATE INDEX IF NOT EXISTS idx_notifications_created_at ON notifications(created_at);
/*
  # Create Admin User

  1. Changes
    - Create admin user in auth.users
    - Create admin profile in profiles table
    - Set appropriate role and permissions
  
  2. Security
    - Password is hashed using Supabase auth
    - Admin role is properly set
*/

-- Create admin user in auth.users
INSERT INTO auth.users (
  instance_id,
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  created_at,
  updated_at,
  confirmation_token,
  recovery_token,
  email_change_token_new,
  email_change,
  last_sign_in_at
) VALUES (
  '00000000-0000-0000-0000-000000000000',
  'ad0c4cd7-6d39-4a34-8b1e-4e1a68d0c0e7',
  'authenticated',
  'authenticated',
  'admin@ewaste-manager.com',
  -- Password: Admin@123!
  crypt('Admin@123!', gen_salt('bf')),
  now(),
  now(),
  now(),
  '',
  '',
  '',
  '',
  now()
) ON CONFLICT (id) DO NOTHING;

-- Create admin profile
INSERT INTO public.profiles (
  id,
  full_name,
  role,
  email,
  created_at,
  updated_at
) VALUES (
  'ad0c4cd7-6d39-4a34-8b1e-4e1a68d0c0e7',
  'System Administrator',
  'admin',
  'admin@ewaste-manager.com',
  now(),
  now()
) ON CONFLICT (id) DO NOTHING;
/*
  # Create Admin User

  1. Changes
    - Create admin user in auth.users
    - Create admin profile in profiles table
    - Set appropriate role and permissions
  
  2. Security
    - Password is properly hashed using Supabase auth
    - Admin role is properly set
*/

-- First, ensure the auth schema exists
CREATE SCHEMA IF NOT EXISTS auth;

-- Create the admin user using Supabase's auth.users() function
DO $$
DECLARE
  admin_uid UUID := 'ad0c4cd7-6d39-4a34-8b1e-4e1a68d0c0e7';
BEGIN
  -- Only insert if the user doesn't exist
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = admin_uid) THEN
    INSERT INTO auth.users (
      id,
      instance_id,
      email,
      encrypted_password,
      email_confirmed_at,
      created_at,
      updated_at,
      raw_app_meta_data,
      raw_user_meta_data,
      is_super_admin,
      role
    ) VALUES (
      admin_uid,
      '00000000-0000-0000-0000-000000000000',
      'admin@ewaste-manager.com',
      crypt('Admin@123!', gen_salt('bf', 10)), -- Using proper password hashing
      NOW(),
      NOW(),
      NOW(),
      '{"provider":"email","providers":["email"]}',
      '{"full_name":"System Administrator"}',
      false,
      'authenticated'
    );
  END IF;
END $$;

-- Create admin profile if it doesn't exist
INSERT INTO public.profiles (
  id,
  full_name,
  role,
  email,
  created_at,
  updated_at,
  points,
  pickups
) VALUES (
  'ad0c4cd7-6d39-4a34-8b1e-4e1a68d0c0e7',
  'System Administrator',
  'admin',
  'admin@ewaste-manager.com',
  now(),
  now(),
  0,
  0
) ON CONFLICT (id) DO NOTHING;
